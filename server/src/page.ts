import { roleFor, safeEqual } from "./auth";
import { APP_LINK, pickLang, T, type Copy, type Lang } from "./i18n";
import { RACE_V } from "./race_js";
import { getStats, type Stats, type StatsPlayer } from "./stats";
import type { Env, GroupRow } from "./types";

// ---------------------------------------------------------------------------
// Owner all-time links: base64url(HMAC-SHA256(secret, "slug|ownerKeyHash|exp")) + "." + exp.
// Binding the owner key hash means rotating the owner key revokes every outstanding link.
// ---------------------------------------------------------------------------

export const OWNER_VIEW_TTL = 15 * 60;
const enc = new TextEncoder();

const b64url = (buf: ArrayBuffer) => {
  let s = "";
  for (const b of new Uint8Array(buf)) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
};

export async function ownerToken(secret: string, slug: string, ownerKeyHash: string, exp: number): Promise<string> {
  const key = await crypto.subtle.importKey("raw", enc.encode(secret), { name: "HMAC", hash: "SHA-256" }, false, [
    "sign",
  ]);
  const sig = await crypto.subtle.sign("HMAC", key, enc.encode(`${slug}|${ownerKeyHash}|${exp}`));
  return `${b64url(sig)}.${exp}`;
}

export async function verifyOwnerToken(
  secret: string | undefined,
  slug: string,
  ownerKeyHash: string,
  token: string | null,
  nowSeconds = Math.floor(Date.now() / 1000),
): Promise<boolean> {
  if (!secret || !token) return false;
  const m = /^[A-Za-z0-9_-]{43}\.(\d{1,12})$/.exec(token);
  if (!m) return false;
  const exp = Number(m[1]);
  // Small allowance for clock skew; anything further out was not minted by us.
  if (exp <= nowSeconds || exp > nowSeconds + OWNER_VIEW_TTL + 60) return false;
  return safeEqual(await ownerToken(secret, slug, ownerKeyHash, exp), token);
}

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

async function groupBySlug(env: Env, slug: string): Promise<GroupRow | null> {
  return env.DB.prepare("SELECT * FROM groups WHERE slug = ?").bind(slug).first<GroupRow>();
}

/** POST /api/g/:slug/owner-view (owner key) → { url } valid for 15 minutes. */
export async function ownerViewRoute(req: Request, env: Env, slug: string): Promise<Response> {
  const group = await groupBySlug(env, slug);
  if (!group) return json({ error: "not found" }, 404);
  const role = await roleFor(req, group);
  if (role === null) return json({ error: "unauthorized" }, 401);
  if (role !== "owner") return json({ error: "forbidden" }, 403);
  if (!env.OWNER_VIEW_SECRET) return json({ error: "owner view not configured" }, 503);
  const exp = Math.floor(Date.now() / 1000) + OWNER_VIEW_TTL;
  const token = await ownerToken(env.OWNER_VIEW_SECRET, group.slug, group.owner_key_hash, exp);
  return json({ url: `${new URL(req.url).origin}/s/${group.slug}/all?t=${token}` });
}

// ---------------------------------------------------------------------------
// HTML helpers
// ---------------------------------------------------------------------------

const ESC: Record<string, string> = { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" };
/** Escapes for HTML text and (quoted) attribute values. */
export const esc = (s: unknown) => String(s).replace(/[&<>"']/g, (c) => ESC[c]!);

const GLYPHS: Record<string, string> = { dollar: "$", yuan: "¥", rmb: "¥", euro: "€", pound: "£", won: "₩", yen: "¥" };
export const glyphOf = (currency: string) => {
  const k = currency.toLowerCase();
  return Object.prototype.hasOwnProperty.call(GLYPHS, k) ? GLYPHS[k]! : "";
};

/** Signed money with two decimals: +$128.00, -$9.00. */
const money = (cents: number, g: string) => (cents < 0 ? "-" : "+") + g + (Math.abs(cents) / 100).toFixed(2);
/** Compact money: drops ".00" for whole amounts (tables, totals tiles). */
const compact = (cents: number, g: string, signed = true) => {
  const a = Math.abs(cents);
  const n = a % 100 === 0 ? String(a / 100) : (a / 100).toFixed(2);
  return (cents < 0 ? "-" : signed ? "+" : "") + g + n;
};
const tone = (cents: number) => (cents >= 0 ? "up" : "dn");

/** Query string from ordered pairs, escaped for use inside an href attribute. */
const qs = (pairs: [string, string][]) => esc("?" + pairs.map(([k, v]) => `${k}=${encodeURIComponent(v)}`).join("&"));

const initial = (name: string) => esc((Array.from(name)[0] ?? "?").toUpperCase());
const avatar = (p: { name: string; color: string }, cls = "av") =>
  `<span class="${cls}" style="background:${p.color}" aria-hidden="true">${initial(p.name)}</span>`;

/** The app's buy-in chip (16-wedge rim, face, open "C" cut), as inline SVG. */
const CHIP = (() => {
  const R = 12, face = R * 0.62, cR = face * 0.74, f = (v: number) => v.toFixed(2);
  let alt = "";
  for (let i = 1; i < 16; i += 2) {
    const a0 = -Math.PI / 2 + (i * Math.PI) / 8, a1 = a0 + Math.PI / 8;
    alt += `M0 0L${f(R * Math.cos(a0))} ${f(R * Math.sin(a0))}A${R} ${R} 0 0 1 ${f(R * Math.cos(a1))} ${f(R * Math.sin(a1))}Z`;
  }
  const cx = f(cR * Math.cos(Math.PI / 6)), cy = f(cR * Math.sin(Math.PI / 6));
  return `<svg class="cm" viewBox="-12 -12 24 24" aria-hidden="true"><circle r="${R}" class="a"/><path d="${alt}" class="b"/><circle r="${f(face)}" class="a"/><path d="M${cx} ${cy}A${f(cR)} ${f(cR)} 0 1 1 ${cx} -${cy}" class="c" stroke-width="${f(face * 0.32)}"/></svg>`;
})();

/** Trim a name for SVG labels (no CSS ellipsis there); CJK counts double. */
function svgName(name: string, units = 8): string {
  let used = 0;
  let out = "";
  for (const ch of Array.from(name)) {
    const w = ch.codePointAt(0)! >= 0x2e80 ? 2 : 1;
    if (used + w > units) return out + "…";
    used += w;
    out += ch;
  }
  return out;
}

const FONTS =
  "https://fonts.googleapis.com/css2?family=Plus+Jakarta+Sans:wght@600;700&family=Noto+Sans+SC:wght@400;500;700&family=Inter:wght@400;500;600&family=DM+Mono:wght@500&display=swap";

const CSS = `
:root{color-scheme:light dark;--bg:#FAFBFD;--s:#fff;--alt:#F1F4F9;--line:#E6EAF0;--ink:#0F172A;--mut:#64748B;--acc:#5B5BD6;--win:#079669;--loss:#E11D48}
@media (prefers-color-scheme:dark){:root{--bg:#0E1117;--s:#161B26;--alt:#1E2533;--line:#2A3242;--ink:#E8ECF4;--mut:#94A3B8;--acc:#818CF8;--win:#34D399;--loss:#FB7185}}
*{box-sizing:border-box;min-width:0}
body{margin:0;background:var(--alt);color:var(--ink);font:15px/1.45 Inter,'Noto Sans SC',system-ui,-apple-system,'PingFang SC',sans-serif;overflow-x:clip;-webkit-text-size-adjust:100%}
a{color:inherit;text-decoration:none}
.page{max-width:480px;margin:0 auto;min-height:100vh;background:var(--bg)}
@media (min-width:481px){.page{border-left:1px solid var(--line);border-right:1px solid var(--line)}}
/* Small phones (iPhone SE and narrower): everything a touch smaller so labels and amounts fit. */
@media (max-width:360px){.page{zoom:.88}}
.ell{overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.bar{display:flex;justify-content:space-between;align-items:center;gap:10px;padding:18px 18px 12px;background:var(--s);border-bottom:1px solid var(--line)}
.bar h2{font:700 24px/1.2 'Plus Jakarta Sans','Noto Sans SC',Inter,sans-serif;margin:0;letter-spacing:-.4px}
.bar .back{display:flex;align-items:center;gap:6px;font:700 24px/1.2 'Plus Jakarta Sans','Noto Sans SC',Inter,sans-serif;letter-spacing:-.4px}
.bar .back b{color:var(--acc);flex:none}
.acts{display:flex;gap:6px;flex:none}
.ib{min-width:34px;height:34px;padding:0 8px;border:1px solid var(--line);border-radius:10px;display:grid;place-items:center;color:var(--acc);font-weight:700;font-size:13px;white-space:nowrap}
.body{padding:12px 14px 28px;display:grid;gap:12px}
.chips{display:flex;gap:6px;overflow-x:auto;scrollbar-width:none}
.chip{flex:none;font-size:13px;font-weight:600;padding:5px 12px;border-radius:999px;background:var(--s);border:1px solid var(--line);color:var(--mut)}
.chip.on{background:var(--acc);border-color:var(--acc);color:#fff}
.hero{border-radius:16px;padding:14px 16px;color:#fff;background:linear-gradient(110deg,#5B5BD6,#8B8BEA);display:grid;grid-template-columns:1fr auto;gap:2px 10px;align-items:center}
.hero small{opacity:.85;font-size:12.5px}.hero b{font:700 21px/1.25 'Plus Jakarta Sans','Noto Sans SC',sans-serif}
.hero .m{font:600 22px 'DM Mono',ui-monospace,monospace;grid-row:span 2}
.hero .full{grid-column:1/-1}
.hero svg{grid-column:1/-1;width:100%;height:38px;margin-top:6px}
.card{background:var(--s);border:1px solid var(--line);border-radius:14px}
.two{display:grid;grid-template-columns:1fr 1fr;gap:8px}
.aw{padding:10px 12px;display:flex;gap:10px;align-items:center}
.aw>div{overflow:hidden}
.aw i{font-style:normal;width:30px;height:30px;border-radius:9px;background:var(--alt);display:grid;place-items:center;flex:none}
.aw small{display:block;color:var(--mut);font-size:12px}.aw em{display:none}.sec.ov{display:none}.aw b{display:block;font-size:14px}
.three{display:grid;grid-template-columns:repeat(3,1fr);gap:8px}
.tile{padding:10px 6px;text-align:center}
.tile small{display:block;font-size:11px;color:var(--mut);letter-spacing:.6px}.tile b{display:block;font:600 20px 'DM Mono',ui-monospace,monospace}
.tile b.sm{font-size:15px;line-height:30px}
.tile b,.tile span{overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.tile span{display:block;font-size:11.5px;color:var(--mut)}
.xt{display:none}
@media (min-width:1100px){
.wide.page{max-width:1100px}
.wide.page.w3{max-width:1440px}
.wide .xt{display:flex}
.wide .body{padding:20px 28px}
.wide .body.cols{grid-template-columns:minmax(300px,400px) minmax(420px,1fr) minmax(280px,340px);gap:16px;align-items:start}
.wide.page.w3{position:relative}
.wide .body.cols{padding-top:16px}
.wide .body.cols>.chips{position:absolute;top:17px;left:50%;transform:translateX(-50%);max-width:50%}
.wide .body.pp{grid-template-columns:minmax(0,1fr) 380px;gap:20px;align-items:start}
.wide .col-l,.wide .col-m,.wide .col-r,.wide .pl,.wide .pr{display:grid;gap:12px;min-width:0}
.wide .col-r,.wide .pr{align-self:stretch;contain:size;grid-template-rows:auto minmax(0,1fr)}
.wide .col-r>.card,.wide .pr>.card{overflow-y:auto;overscroll-behavior:contain;scrollbar-width:thin}
.wide .col-l>.two{grid-template-columns:1fr;gap:0;background:var(--s);border:1px solid var(--line);border-radius:14px;overflow:hidden;align-content:space-evenly}
.wide .col-l>.two>.aw{border:0;border-radius:0;padding:5px 12px}
.wide .col-l>.two>.aw+.aw{border-top:1px solid var(--line)}
.wide .aw i{width:26px;height:26px;font-size:14px}
.wide .aw>div{flex:1;min-width:0;display:grid;grid-template-columns:minmax(0,1fr) auto;grid-template-areas:"l v" "w v";column-gap:12px;align-items:center}
.wide .aw small{grid-area:l;color:var(--ink,inherit);font-weight:600;font-size:12.5px}
.wide .aw b.ell{grid-area:v;font-size:13px;text-align:right;white-space:normal;overflow:visible;text-overflow:clip;max-width:170px;line-height:1.3}
.wide .aw em{grid-area:w;display:block;font-style:normal;font-size:11px;line-height:1.3;color:var(--mut)}
.wide .race.rp{display:none}
.wide .sec.ov{display:flex}.wide .race.rw{display:flex}
.wide .race.rw svg{width:100%}
.wide .race.rw{padding:8px 6px 6px}
.wide .col-l>.hero{padding-top:12px;padding-bottom:12px}
.wide .col-l,.wide .col-m{align-self:stretch}.wide .col-l{grid-template-rows:auto auto 1fr auto}
.wide .col-m{grid-template-rows:auto minmax(0,1fr)}
.wide .race.rw{flex-direction:column;justify-content:center}
}
.col-l,.col-m,.col-r,.pl,.pr{display:contents}
.sec{display:flex;justify-content:space-between;align-items:baseline;gap:8px;margin-top:4px}
.sec h3{font:700 17px 'Plus Jakarta Sans','Noto Sans SC',sans-serif;margin:0}.sec span{font-size:12.5px;color:var(--mut)}
.race{padding:10px 8px 6px;position:relative}.race.rw{display:none}
.race svg{user-select:none;-webkit-user-select:none;cursor:pointer}
.tip{position:absolute;top:6px;z-index:2;background:var(--s);border:1px solid var(--line);border-radius:10px;padding:6px 9px;box-shadow:0 4px 14px rgba(15,23,42,.12);font-size:12px;line-height:1.5;pointer-events:none;min-width:120px}
.tip b{display:block;font-size:11px;color:var(--mut);font-weight:600}
.tip .r{display:flex;gap:6px;align-items:center;white-space:nowrap}
.tip .r i{width:7px;height:7px;border-radius:50%;flex:none}
.tip .n{flex:1;overflow:hidden;text-overflow:ellipsis;max-width:90px}
.tip .up,.tip .dn{font:600 12px 'DM Mono',ui-monospace,monospace}
.tip .ch{font:500 11px 'DM Mono',ui-monospace,monospace;color:var(--mut)}
.tip .more{display:block;color:var(--mut);line-height:1}
.hint{font-size:11px;color:var(--mut);text-align:center;margin-top:2px}
.pk{display:flex;gap:6px;overflow-x:auto;scrollbar-width:none;padding:8px 2px 2px;-webkit-overflow-scrolling:touch}
.pk::-webkit-scrollbar{display:none}
.pk button{flex:none;display:inline-flex;align-items:center;gap:5px;font:600 12px Inter,'Noto Sans SC',sans-serif;padding:5px 10px;border-radius:999px;border:1px solid var(--line);background:var(--s);color:var(--ink)}
.pk button i{width:8px;height:8px;border-radius:50%}
.pk button.on{border-color:currentColor;background:var(--alt)}
.race svg{width:100%;height:auto;display:block}
.st{display:grid;grid-template-columns:16px 30px 1fr auto;gap:4px 10px;align-items:center;padding:11px 12px;border-top:1px solid var(--line)}
.st:first-child{border-top:0}
.rk{color:var(--mut);font-size:12.5px}
.av{width:30px;height:30px;border-radius:50%;color:#fff;font-weight:700;font-size:13px;display:grid;place-items:center;flex:none}
.nm{display:flex;gap:6px;align-items:center;font-weight:600}
.pill{flex:none;font:500 11px 'DM Mono',ui-monospace,monospace;background:var(--alt);color:var(--mut);border-radius:999px;padding:1px 7px;display:inline-flex;gap:4px;align-items:center}
.pill.hi{background:color-mix(in srgb,var(--acc) 12%,transparent);color:var(--acc);font-weight:600}
.cm{width:11px;height:11px;flex:none}.cm .a{fill:var(--acc)}.cm .b{fill:color-mix(in srgb,var(--acc) 45%,var(--s))}.cm .c{fill:none;stroke:var(--alt)}
.leg{display:inline-flex;gap:4px;align-items:center}
.pill.bare{padding:0;background:none}
.money{font:600 14.5px 'DM Mono',ui-monospace,monospace;text-align:right;white-space:nowrap}
.up{color:var(--win)}.dn{color:var(--loss)}
.meta{grid-column:3/-1;display:flex;justify-content:space-between;align-items:center;gap:8px}
.form{display:flex;gap:3px}.form i{width:9px;height:9px;border-radius:3px;background:var(--alt)}
.form i.w{background:var(--win)}.form i.l{background:var(--loss)}.form i.z{background:var(--mut)}
.sub{font-size:12px;color:var(--mut)}
.bt{grid-column:3/-1;height:4px;border-radius:3px;background:var(--alt);position:relative}
.bt i{position:absolute;top:0;bottom:0;border-radius:3px}
.bt i.w{background:var(--win)}.bt i.l{background:var(--loss)}
.b.up{fill:var(--win)}.b.dn{fill:var(--loss)}.b.z{fill:var(--mut)}
.bl.up{fill:var(--win)}.bl.dn{fill:var(--loss)}
.pd{padding:14px 16px;display:flex;gap:12px;align-items:center}
.pd>div{overflow:hidden}
.pd .av{width:46px;height:46px;font-size:18px}
.pd b{font:700 20px/1.25 'Plus Jakarta Sans','Noto Sans SC',sans-serif;display:block}
.pd .money{margin-left:auto;font-size:18px}
.grid6{display:grid;grid-template-columns:repeat(3,1fr)}
.grid6 div{padding:10px 12px;border-top:1px solid var(--line);border-left:1px solid var(--line)}
.grid6 div:nth-child(3n+1){border-left:0}.grid6 div:nth-child(-n+3){border-top:0}
.grid6 small{display:block;font-size:11.5px;color:var(--mut)}.grid6 b{font:600 15px 'DM Mono',ui-monospace,monospace}
.grid6 b.txt{font:600 15px Inter,'Noto Sans SC',sans-serif}
.gl{display:grid;grid-template-columns:44px 1fr auto;gap:10px;align-items:center;padding:10px 12px;border-top:1px solid var(--line);font-size:14px}
.gl:first-child{border-top:0}
.dt{font-size:11px;color:var(--mut);text-align:center;line-height:1.1}.dt b{display:block;font-size:15px;color:var(--ink)}
.empty{padding:22px 16px;text-align:center;color:var(--mut);font-weight:600}
.heat{overflow-x:auto;padding:8px}
.heat table{width:100%;border-collapse:separate;border-spacing:3px}
.heat th{font-size:11.5px;color:var(--mut);font-weight:600;white-space:nowrap}
.heat td.n{font-size:13.5px;font-weight:600;padding-right:4px;max-width:110px}
.heat td.c{font:600 12.5px 'DM Mono',ui-monospace,monospace;text-align:center;padding:9px 4px;border-radius:6px;white-space:nowrap}
.heat td.x{color:var(--mut);text-align:center}
.heat td.money{font-size:13px;padding-left:4px}
.msg{padding:56px 24px;text-align:center;display:grid;gap:10px}
.msg h1{font:700 22px/1.3 'Plus Jakarta Sans','Noto Sans SC',Inter,sans-serif;margin:0}
.msg p{margin:0;color:var(--mut)}
.msg hr{border:0;border-top:1px solid var(--line);width:60%;margin:14px auto}
`;

const CSP = [
  "default-src 'self'",
  "script-src 'self'",
  "style-src 'self' 'unsafe-inline' https://fonts.googleapis.com",
  "font-src 'self' https://fonts.gstatic.com",
  "img-src 'self' data:",
  "base-uri 'none'",
  "form-action 'none'",
  "frame-ancestors 'none'",
].join("; ");

function shell(htmlLang: string, title: string, body: string, wide = false, mainCls = ""): string {
  return `<!DOCTYPE html><html lang="${htmlLang}"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<meta name="referrer" content="no-referrer">
<title>${esc(title)}</title>
<link href="${FONTS}" rel="stylesheet">
<style>${CSS}</style></head>
<body><main class="page${wide ? " wide" : ""}${mainCls}">${body}</main>${body.includes("data-race=") || body.includes("data-bars=") ? `<script src="/assets/race.js?v=${RACE_V}" defer></script>` : ""}</body></html>`;
}

function html(body: string, status: number, cacheControl: string, vary = true): Response {
  const headers: Record<string, string> = {
    "Content-Type": "text/html; charset=utf-8",
    "Cache-Control": cacheControl,
    "X-Robots-Tag": "noindex",
    "Content-Security-Policy": CSP,
    "Referrer-Policy": "no-referrer",
    "X-Content-Type-Options": "nosniff",
  };
  if (vary) headers["Vary"] = "Accept-Language";
  return new Response(body, { status, headers });
}

const PUBLIC = "public, max-age=60";

function messagePage(c: Copy, status: number, h: string, p: string): Response {
  return html(shell(c.htmlLang, h, `<div class="msg"><h1>${esc(h)}</h1><p>${esc(p)}</p></div>`), status, "no-store");
}
const notFound = (c: Copy) => messagePage(c, 404, c.notFound, c.notFoundSub);
const forbidden = (c: Copy) => messagePage(c, 403, c.forbidden, c.forbiddenSub);

// ---------------------------------------------------------------------------
// Charts (inline SVG)
// ---------------------------------------------------------------------------

function spark(values: number[], w: number, h: number): string {
  const arr = values.length > 1 ? values : [0, ...values];
  const mn = Math.min(0, ...arr);
  const mx = Math.max(0, ...arr);
  const x = (k: number) => (k * w) / (arr.length - 1);
  const y = (v: number) => h - 2 - ((v - mn) / (mx - mn || 1)) * (h - 4);
  const d = arr.map((v, k) => `${k ? "L" : "M"}${x(k).toFixed(1)} ${y(v).toFixed(1)}`).join("");
  return `<svg viewBox="0 0 ${w} ${h}" preserveAspectRatio="none" aria-hidden="true"><path d="M0 ${y(0).toFixed(1)}H${w}" stroke="rgba(255,255,255,.35)" stroke-dasharray="3 3"/><path d="${d}" fill="none" stroke="#fff" stroke-width="2.2" stroke-linejoin="round" vector-effect="non-scaling-stroke"/></svg>`;
}

/** Short axis money: whole units, "k" from 1000. */
const axisMoney = (cents: number, g: string) => {
  const v = Math.abs(cents) / 100;
  const n = v >= 1000 ? `${+(v / 1000).toFixed(1)}k` : String(Math.round(v));
  return (cents < 0 ? "-" : cents > 0 ? "+" : "") + g + n;
};

/** Gridlines: the smallest 1/2/5 step needing at most [bands] bands; bounds snap to it. */
function niceTicks(mn: number, mx: number, bands: number) {
  const mag = 10 ** Math.floor(Math.log10((mx - mn) / bands));
  const step = [1, 2, 5, 10, 20].map((k) => k * mag).find((v) => Math.ceil(mx / v) - Math.floor(mn / v) <= bands)!;
  const lo = Math.floor(mn / step) * step, hi = Math.ceil(mx / step) * step;
  const ticks: number[] = [];
  for (let v = lo; v <= hi + step / 2; v += step) ticks.push(v);
  return { mn: lo, mx: hi, ticks };
}

/** Labelled lines: everyone when few, else the top 3 and bottom 3. */
const LABEL_ALL = 8;

/** Phone size, or the wide-screen size (a wider canvas so text stays small and more players get labels). */
const RACE_PHONE = { w: 340, h: 300, r: 96, edge: 3, name: 7, cls: "rp" };
const RACE_WIDE = { w: 600, h: 560, r: 128, edge: 5, name: 11, cls: "rw" };

function raceChart(s: Stats, c: Copy, g: string, size = RACE_PHONE): string {
  const n = s.games.length;
  const ps = s.players;
  const { w, r, h } = size;
  const t = 12, b = 18;
  const vals = ps.flatMap((p) => p.cumulative.filter((v): v is number => v !== null));
  let mn = Math.min(0, ...vals);
  let mx = Math.max(0, ...vals);
  if (mx === mn) mx = mn + 100;
  // Gridlines on a 1/2/5 step, at most ~5 of them.
  const nt = niceTicks(mn, mx, 7);
  mn = nt.mn;
  mx = nt.mx;
  const ticks = nt.ticks;
  const l = 6 + 6.2 * Math.max(...ticks.map((v) => axisMoney(v, g).length));
  const x = (k: number) => (n > 1 ? l + (k * (w - l - r)) / (n - 1) : l + (w - l - r) / 2);
  const y = (v: number) => t + ((mx - v) / (mx - mn)) * (h - t - b);
  const f = (v: number) => v.toFixed(1);
  const font = `font-family="Inter, 'Noto Sans SC', sans-serif"`;
  const axis = `font-size="10" fill="currentColor" opacity=".55" ${font}`;
  let svg = `<svg viewBox="0 0 ${w} ${h}" role="img" aria-label="${esc(c.race)}">`;
  for (const v of ticks) {
    svg += `<path d="M${f(l)} ${f(y(v))}H${w - r}" stroke="currentColor" opacity="${v === 0 ? 0.3 : 0.1}"${v === 0 ? ' stroke-dasharray="3 3"' : ""}/>`;
    svg += `<text x="${f(l - 4)}" y="${f(y(v) + 3.5)}" text-anchor="end" ${axis}>${esc(axisMoney(v, g))}</text>`;
  }
  const ends = new Map<string, readonly [number, number]>();
  const labelled = new Set(ps.length <= LABEL_ALL ? ps.map((p) => p.key) : [...ps.slice(0, size.edge), ...ps.slice(-size.edge)].map((p) => p.key));
  // Unlabelled lines first and faded; labelled on top; the leader last and thickest.
  const order = [...ps.filter((p) => !labelled.has(p.key)), ...ps.filter((p) => labelled.has(p.key)).reverse()];
  order.forEach((p) => {
    const on = labelled.has(p.key);
    const lead = p === ps[0];
    const pts = p.cumulative.map((v, k) => (v === null ? null : [x(k), y(v)] as const)).filter((q) => q !== null);
    if (!pts.length) return;
    const d = pts.map((q, k) => `${k ? "L" : "M"}${f(q[0])} ${f(q[1])}`).join("");
    const end = pts[pts.length - 1]!;
    ends.set(p.key, end);
    svg += `<path data-k="${esc(p.key)}" d="${d}" fill="none" stroke="${p.color}" stroke-width="${lead ? 3 : on ? 1.8 : 1.2}" opacity="${lead ? 1 : on ? 0.85 : 0.22}" stroke-linejoin="round"/>`;
    if (on) svg += `<circle data-k="${esc(p.key)}" cx="${f(end[0])}" cy="${f(end[1])}" r="3" fill="${p.color}"/>`;
  });
  // End labels, pushed apart so they never overlap, then kept inside the plot.
  const lp = ps.filter((p) => labelled.has(p.key));
  const ys = lp.map((p) => y(p.netCents));
  // One line per label (name, latest total): 12 units apart.
  for (let i = 1; i < ys.length; i++) ys[i] = Math.max(ys[i]!, ys[i - 1]! + 12);
  for (let i = ys.length - 1; i >= 0; i--) ys[i] = Math.min(ys[i]!, i === ys.length - 1 ? h - b - 10 : ys[i + 1]! - 12);
  for (let i = 0; i < ys.length; i++) ys[i] = Math.max(ys[i]!, i === 0 ? t : ys[i - 1]! + 12);
  lp.forEach((p, i) => {
    const ly = ys[i]! + 3.5;
    const e = ends.get(p.key) ?? ([x(n - 1), y(p.netCents)] as const);
    // Connector from the line's end to its (possibly pushed) label.
    svg += `<path class="lk" d="M${f(e[0])} ${f(e[1])}L${w - r + 4} ${f(e[1])}L${w - r + 11} ${f(ly - 3.5)}" stroke="${p.color}" stroke-width="1" fill="none" opacity=".7" data-k="${esc(p.key)}"/>`;
    const tot = compact(Math.round(p.netCents / 100) * 100, ""); // whole yuan keeps labels inside the chart
    svg += `<text data-k="${esc(p.key)}" x="${w - r + 14}" y="${f(ly)}" font-size="10.5" ${font} font-weight="600" fill="${p.color}">${esc(svgName(p.name, tot.length > 5 ? size.name - 2 : size.name))} <tspan font-size="9.5" font-family="'DM Mono', ui-monospace, monospace" font-weight="500">${esc(tot)}</tspan></text>`;
  });
  if (n) {
    svg += `<text x="${f(l)}" y="${h - 3}" ${axis}>${esc(c.day(s.games[0]!.date))}</text>`;
    if (n > 1) svg += `<text x="${w - r}" y="${h - 3}" text-anchor="end" ${axis}>${esc(c.day(s.games[n - 1]!.date))}</text>`;
  }
  const data = {
    w,
    y0: t,
    y1: h - b,
    g,
    x: s.games.map((_, k) => +f(x(k))),
    d: s.games.map((gm) => c.day(gm.date)),
    p: ps.map((p) => ({ k: p.key, n: p.name, c: p.color, v: p.cumulative, y: p.cumulative.map((v) => (v === null ? null : +f(y(v)))) })),
  };
  return `<div class="card race ${size.cls}" data-race="${esc(JSON.stringify(data))}">${svg}</svg><div class="hint">${esc(c.raceHint)}</div></div>`;
}

function barsChart(s: Stats, p: StatsPlayer, c: Copy, g: string): string {
  // Only the nights this player played, so every bar has room for its number.
  const played = p.perGame.flatMap((v, k) => (v === null ? [] : [{ v, k }]));
  const n = played.length;
  const w = 340, t = 14, b = 30, h = 170;
  const vals = played.map((q) => q.v);
  const nt = niceTicks(Math.min(0, ...vals), Math.max(1, ...vals), 4);
  const l = 6 + 6.2 * Math.max(...nt.ticks.map((v) => axisMoney(v, g).length));
  const y = (v: number) => t + ((nt.mx - v) / (nt.mx - nt.mn)) * (h - t - b);
  const slot = (w - l) / n;
  const gap = Math.min(8, slot * 0.28);
  const bwid = slot - gap;
  const f = (v: number) => v.toFixed(1);
  const font = `font-family="Inter, 'Noto Sans SC', sans-serif"`;
  const axis = `font-size="10" fill="currentColor" opacity=".55" ${font}`;
  // Numbers on every bar when they fit; otherwise only the best and worst (tap for the rest).
  const fit = slot >= 24;
  const best = Math.max(...vals), worst = Math.min(...vals);
  let svg = `<svg viewBox="0 0 ${w} ${h}" role="img" aria-label="${esc(c.every)}">`;
  for (const v of nt.ticks) {
    svg += `<path d="M${f(l)} ${f(y(v))}H${w}" stroke="currentColor" opacity="${v === 0 ? 0.3 : 0.1}"/>`;
    svg += `<text x="${f(l - 4)}" y="${f(y(v) + 3.5)}" text-anchor="end" ${axis}>${esc(axisMoney(v, g))}</text>`;
  }
  const xs: number[] = [];
  played.forEach(({ v }, i) => {
    const x = l + i * slot + gap / 2;
    xs.push(+f(x + bwid / 2));
    const top = v > 0 ? y(v) : y(0), hh = Math.max(2, Math.abs(y(v) - y(0)));
    svg += `<rect class="b ${v === 0 ? "z" : tone(v)}" x="${f(x)}" y="${f(v === 0 ? y(0) - 1 : top)}" width="${f(bwid)}" height="${f(v === 0 ? 2 : hh)}" rx="${Math.min(3, bwid / 2).toFixed(1)}"/>`;
    if (fit || ((v === best || v === worst) && v !== 0)) {
      const ly = v >= 0 ? y(v) - 4 : y(v) + 11;
      svg += `<text x="${f(x + bwid / 2)}" y="${f(ly)}" text-anchor="middle" font-size="9.5" font-weight="600" ${font} class="bl ${tone(v)}">${esc(axisMoney(v, ""))}</text>`;
    }
  });
  svg += `<text x="${f(l)}" y="${h - 4}" ${axis}>${esc(c.day(s.games[played[0]!.k]!.date))}</text>`;
  if (n > 1) svg += `<text x="${w}" y="${h - 4}" text-anchor="end" ${axis}>${esc(c.day(s.games[played[n - 1]!.k]!.date))}</text>`;
  const data = { w, g, x: xs, d: played.map((q) => c.day(s.games[q.k]!.date)), v: vals, bi: played.map((q) => s.games[q.k]!.players.find((x) => x.key === p.key)?.buyIns ?? 0), bil: c.bi };
  return `<div class="card race" data-bars="${esc(JSON.stringify(data))}">${svg}</svg></div>`;
}

// ---------------------------------------------------------------------------
// Pages
// ---------------------------------------------------------------------------

interface Ctx {
  c: Copy;
  lang: Lang;
  g: string;
  group: GroupRow;
  /** Rendered inside the app's viewer (`app=1`): no title bar / language switch; links keep the flag. Render-only. */
  app: boolean;
}

/** Reads the render-only in-app viewer flag. */
const appFlag = (url: URL) => url.searchParams.get("app") === "1";
/** In-page link query string; carries `app=1` when rendering for the in-app viewer. */
const link = (cx: Ctx, pairs: [string, string][]) => qs(cx.app ? [...pairs, ["app", "1"]] : pairs);

const other = (l: Lang): Lang => (l === "en" ? "zh" : "en");
const langLink = (cx: Ctx, pairs: [string, string][]) =>
  `<a class="ib" href="${qs([...pairs, ["lang", other(cx.lang)]])}" lang="${T[other(cx.lang)].htmlLang}" aria-label="${esc(cx.c.otherLangLabel)}">${cx.c.otherLang}</a>`;

function seasonChips(cx: Ctx, s: Stats, hrefBase = ""): string {
  return `<nav class="chips">${s.seasons
    .map((x) =>
      x.id === s.season.id
        ? `<span class="chip on" aria-current="page">${esc(x.name)}</span>`
        : `<a class="chip" href="${hrefBase}${link(cx, [["season", x.id], ["lang", cx.lang]])}">${esc(x.name)}</a>`,
    )
    .join("")}</nav>`;
}

function hero(label: string, name: string, cents: number, g: string, extra: string): string {
  return `<div class="hero"><small>${esc(label)}</small><span class="m">${money(cents, g)}</span><b class="ell">${esc(name)}</b>${extra}</div>`;
}

/** Award winners in a tile: one name, or the first plus how many more ("Dylan +2"), so the number always fits. */

function awardsRow(cx: Ctx, s: Stats): string {
  if (s.totals.games < 2) return "";
  const { c, g } = cx;
  const a = s.awards;
  // Ties: spell every name out.
  const tieName = (xs: string[]) => xs.join(cx.lang === "zh" ? "、" : ", ");
  const names = (xs: string[]) => esc(tieName(xs));
  const tile = (icon: string, label: string, value: string, why: string, extra = "") =>
    `<div class="card aw${extra}"><i aria-hidden="true">${icon}</i><div><small>${esc(label)}</small><b class="ell">${value}</b><em>${esc(why)}</em></div></div>`;
  // Comeback: show where the climb started (season low) and where they are now.
  const cb = a.comeback && a.comeback.keys.length === 1 && s.players.find((p) => p.key === a.comeback!.keys[0]);
  const tiles = [
    a.hotStreak && tile("🔥", c.hot, esc(c.hotv(tieName(a.hotStreak.names), a.hotStreak.count)), c.why.hot),
    a.coldStreak && tile("🧊", c.cold, esc(c.coldv(tieName(a.coldStreak.names), a.coldStreak.count)), c.why.cold),
    a.biggestNight && tile("💥", c.big, `${names(a.biggestNight.names)} ${compact(a.biggestNight.cents, g)}`, c.why.big),
    a.worstNight && tile("💀", c.worst1, `${names(a.worstNight.names)} ${compact(a.worstNight.cents, g)}`, c.why.worst),
    a.rollercoaster && tile("🎢", c.roller, `${names(a.rollercoaster.names)} ${compact(a.rollercoaster.cents, g, false)}`, c.why.roller, " xt"),
    a.comeback && tile("🚀", c.comeback, `${names(a.comeback.names)} ${cb ? `<span style="white-space:nowrap">${compact(cb.netCents - a.comeback.cents, g)} → ${compact(cb.netCents, g)}</span>` : compact(a.comeback.cents, g)}`, c.why.comeback, " xt"),
    a.atm && tile("🏧", c.atm, esc(`${tieName(a.atm.names)} · ${c.atmv(a.atm.perNight.toFixed(1))}`), c.why.atm, " xt"),
    a.rebuyKing && tile("🐳", c.rebuy, `${names(a.rebuyKing.names)} · ${esc(c.rebuyv(a.rebuyKing.count))}`, c.why.rebuy, " xt"),
    a.wildestNight && tile("🎰", c.wild, esc(`${c.day(a.wildestNight.date)} · ${compact(a.wildestNight.cents, g, false)}`), c.why.wild, " xt"),
    a.nightWinner && tile("🚜", c.nw, esc(`${c.nwv(a.nightWinner.count)} · ${tieName(a.nightWinner.names)}`), c.why.nw, " xt"),
  ].filter(Boolean);
  return tiles.length ? `<div class="two">${tiles.join("")}</div>` : "";
}

function standings(cx: Ctx, s: Stats): string {
  const { c, g } = cx;
  const max = Math.max(1, ...s.players.map((p) => Math.abs(p.netCents)));
  const rows = s.players.map((p, r) => {
    const w = (Math.abs(p.netCents) / max) * 50;
    const left = p.netCents >= 0 ? 50 : 50 - w;
    const dots = p.last5
      .map((v) => `<i class="${v > 0 ? "w" : v < 0 ? "l" : "z"}"></i>`)
      .join("");
    return `<a class="st" href="${link(cx, [["p", p.key], ["season", s.season.id], ["lang", cx.lang]])}"><span class="rk">${r + 1}</span>${avatar(p)}<span class="nm"><span class="ell">${esc(p.name)}</span> <span class="pill${p.buyIns >= 2 ? " hi" : ""}">${CHIP}${p.buyIns}</span></span><span class="money ${tone(p.netCents)}">${money(p.netCents, g)}</span><div class="bt"><i class="${p.netCents >= 0 ? "w" : "l"}" style="left:${left.toFixed(2)}%;width:${w.toFixed(2)}%"></i></div><div class="meta"><span class="sub">${esc(c.ng(p.games))}</span><span class="form">${dots}</span></div></a>`;
  });
  return `<div class="sec"><h3>${esc(c.stand)}</h3><span class="leg">${CHIP}${esc(c.bi)} · ${esc(c.last5)}</span></div><div class="card">${rows.join("")}</div>`;
}

function overview(cx: Ctx, s: Stats, lastLeader: { season: string; player: StatsPlayer } | null): string {
  const { c, g, group } = cx;
  const top = cx.app
    ? ""
    : `<div class="bar"><h2 class="ell">${esc(group.name)}</h2><div class="acts">${langLink(cx, [["season", s.season.id]])}</div></div>`;
  let body = seasonChips(cx, s);
  if (!s.games.length || !s.players.length) {
    body += `<div class="card empty">${esc(c.empty(s.season.name))}</div>`;
    if (lastLeader)
      body += hero(`${c.lastLeader} · ${lastLeader.season}`, lastLeader.player.name, lastLeader.player.netCents, g, "");
    return top + `<div class="body">${body}</div>`;
  }
  const lead = s.players[0]!;
  let left = `<div class="sec ov"><h3>${esc(c.overview)}</h3></div>`;
  left += hero(c.leader, lead.name, lead.netCents, g, spark(lead.cumulative.filter((v): v is number => v !== null), 300, 38));
  left += awardsRow(cx, s);
  const tileNum = (v: string) => `<b${Array.from(v).length > 6 ? ' class="sm"' : ""}>${esc(v)}</b>`;
  const perNight = Math.round(s.totals.movedCents / s.totals.games / 100) * 100;
  left += `<div class="three">
<div class="card tile"><small>${esc(c.games)}</small><b>${s.totals.games}</b><span>${esc(c.since(c.day(s.games[0]!.date)))}</span></div>
<div class="card tile"><small>${esc(c.moved)}</small>${tileNum(compact(Math.round(s.totals.movedCents / 100) * 100, g, false))}<span>${esc(c.pern(compact(perNight, g, false)))}</span></div>
<div class="card tile"><small>${esc(c.players)}</small><b>${s.players.length}</b><span>${esc(c.ppn(s.totals.avgPlayers))}</span></div>
</div>`;
  const mid = `<div class="sec"><h3>${esc(c.race)}</h3><span>${esc(c.running)}</span></div>${raceChart(s, c, g)}${cx.app ? "" : raceChart(s, c, g, RACE_WIDE)}`;
  return top + `<div class="body cols">${body}<div class="col-l">${left}</div><div class="col-m">${mid}</div><div class="col-r">${standings(cx, s)}</div></div>`;
}

function playerPage(cx: Ctx, s: Stats, p: StatsPlayer): string {
  const { c, g } = cx;
  const rank = s.players.indexOf(p) + 1;
  const back = link(cx, [["season", s.season.id], ["lang", cx.lang]]);
  const lang = cx.app ? "" : langLink(cx, [["p", p.key], ["season", s.season.id]]);
  // In the app's viewer, back is the app's own (arrow, swipe, Android back): no in-page link.
  const title = cx.app
    ? `<span class="back"><span class="ell">${esc(p.name)}</span></span>`
    : `<a class="back" href="${back}" aria-label="${esc(c.back)}"><b>‹</b><span class="ell">${esc(p.name)}</span></a>`;
  const top = `<div class="bar">${title}<div class="acts"><span class="ib">${esc(s.season.name)}</span>${lang}</div></div>`;
  const avg = Math.round(p.netCents / p.games);
  const recent: string[] = [];
  for (let i = s.games.length - 1; i >= 0; i--) {
    const gm = s.games[i]!;
    const me = gm.players.find((x) => x.key === p.key);
    if (!me) continue;
    recent.push(
      `<div class="gl"><div class="dt">${esc(c.mon(gm.date))}<b>${Number(gm.date.slice(8, 10))}</b></div><span>${esc(c.gl(me.buyIns))} <span class="sub">· ${esc(c.np(gm.players.length))}</span></span><span class="money ${tone(me.netCents)}">${money(me.netCents, g)}</span></div>`,
    );
  }
  const body = `<div class="pl"><div class="card pd">${avatar(p)}<div><b class="ell">${esc(p.name)}</b><span class="sub">${esc(c.rankline(rank, p.games))}</span></div><span class="money ${tone(p.netCents)}">${money(p.netCents, g)}</span></div>
<div class="sec"><h3>${esc(c.every)}</h3><span>${esc(c.won(p.wins, p.games))}</span></div>
${barsChart(s, p, c, g)}
<div class="card grid6">
<div><small>${esc(c.wr)}</small><b>${Math.round((p.wins / p.games) * 100)}%</b></div>
<div><small>${esc(c.avg)}</small><b class="${tone(avg)}">${money(avg, g)}</b></div>
<div><small>${esc(c.bi)}</small><b>${p.buyIns}</b></div>
<div><small>${esc(c.best)}</small><b class="${tone(p.bestCents)}">${money(p.bestCents, g)}</b></div>
<div><small>${esc(c.worst)}</small><b class="${tone(p.worstCents)}">${money(p.worstCents, g)}</b></div>
<div><small>${esc(c.streak)}</small><b class="txt">${esc(c.streakv(p.streak))}</b></div>
</div></div>
<div class="pr"><div class="sec"><h3>${esc(c.recent)}</h3><span></span></div>
<div class="card">${recent.join("")}</div></div>`;
  return top + `<div class="body pp">${body}</div>`;
}

function allTimePage(cx: Ctx, s: Stats, token: string): string {
  const { c, g, group } = cx;
  const top = cx.app
    ? ""
    : `<div class="bar"><h2 class="ell">${esc(group.name)}</h2><div class="acts">${langLink(cx, [["t", token]])}</div></div>`;
  const base = `/s/${encodeURIComponent(group.slug)}`;
  const chips = `<nav class="chips">${s.seasons
    .map((x) =>
      group.public
        ? `<a class="chip" href="${base}${link(cx, [["season", x.id], ["lang", cx.lang]])}">${esc(x.name)}</a>`
        : `<span class="chip">${esc(x.name)}</span>`,
    )
    .join("")}<span class="chip on" aria-current="page">${esc(c.all)}</span></nav>`;
  if (!s.players.length) return top + `<div class="body">${chips}<div class="card empty">${esc(c.empty(c.all))}</div></div>`;
  const lead = s.players[0]!;
  const cols = s.bySeason ?? [];
  const amax = Math.max(1, ...cols.flatMap((x) => Object.values(x.nets).map(Math.abs)));
  const cell = (v: number | undefined) => {
    if (v === undefined) return `<td class="c x">–</td>`;
    const a = Math.min(1, Math.abs(v) / amax);
    const bg = v >= 0 ? `rgba(7,150,105,${(0.08 + a * 0.5).toFixed(3)})` : `rgba(225,29,72,${(0.08 + a * 0.5).toFixed(3)})`;
    return `<td class="c" style="background:${bg}">${v === 0 ? "0" : compact(v, "")}</td>`;
  };
  const head = `<tr><th></th>${cols.map((x) => `<th>${esc(x.name)}</th>`).join("")}<th>${esc(c.allCol)}</th></tr>`;
  const rows = s.players
    .map(
      (p) =>
        `<tr><td class="n"><span class="ell" style="display:block">${esc(p.name)}</span></td>${cols.map((x) => cell(x.nets[p.key])).join("")}<td class="money ${tone(p.netCents)}">${compact(p.netCents, g)}</td></tr>`,
    )
    .join("");
  const body = `${chips}
${hero(c.allLead, lead.name, lead.netCents, g, `<small class="full">${esc(c.allSub(cols.length, s.totals.games))}</small>`)}
<div class="sec"><h3>${esc(c.sbs)}</h3><span>${esc(c.net(g))}</span></div>
<div class="card heat"><table>${head}${rows}</table></div>`;
  return top + `<div class="body">${body}</div>`;
}

/** Swap the stable English anonymised label for the page language (stats key `anon:N`). */
function localise(s: Stats, c: Copy): Stats {
  const label = (key: string, name: string) => (key.startsWith("anon:") ? c.anon(key.slice(5)) : name);
  const award = <A extends { names: string[]; keys: string[] }>(a: A | null): A | null =>
    a && { ...a, names: a.keys.map((k, i) => label(k, a.names[i]!)) };
  return {
    ...s,
    players: s.players.map((p) => ({ ...p, name: label(p.key, p.name) })),
    games: s.games.map((g) => ({ ...g, players: g.players.map((p) => ({ ...p, name: label(p.key, p.name) })) })),
    awards: {
      hotStreak: award(s.awards.hotStreak),
      biggestNight: award(s.awards.biggestNight),
      coldStreak: award(s.awards.coldStreak),
      worstNight: award(s.awards.worstNight),
      rollercoaster: award(s.awards.rollercoaster),
      comeback: award(s.awards.comeback),
      atm: award(s.awards.atm),
      rebuyKing: award(s.awards.rebuyKing),
      wildestNight: s.awards.wildestNight,
      nightWinner: award(s.awards.nightWinner),
    },
  };
}

/** GET /s/:slug — season overview, or a player page with ?p=. */
export async function publicPage(req: Request, env: Env, slug: string): Promise<Response> {
  const url = new URL(req.url);
  const lang = pickLang(url, req);
  const c = T[lang];
  const group = await groupBySlug(env, slug);
  if (!group || !group.public) return notFound(c);
  const season = url.searchParams.get("season");
  if (season === "all") return notFound(c); // all-time is owner only (signed link)
  const raw = await getStats(env, group, season);
  if (!raw) return notFound(c);
  const s = localise(raw, c);
  const cx: Ctx = { c, lang, g: glyphOf(group.currency), group, app: appFlag(url) };
  // The in-app viewer's Refresh must show fresh data; browsers keep the short cache.
  const cache = cx.app ? "no-store" : PUBLIC;
  const p = url.searchParams.get("p");
  if (p !== null) {
    const player = s.players.find((x) => x.key === p);
    if (!player) return notFound(c);
    return html(shell(c.htmlLang, `${player.name} · ${group.name}`, playerPage(cx, s, player), !cx.app), 200, cache);
  }
  let lastLeader: { season: string; player: StatsPlayer } | null = null;
  if (!s.games.length || !s.players.length) {
    const prev = s.seasons[s.seasons.findIndex((x) => x.id === s.season.id) + 1];
    if (prev && s.seasons.some((x) => x.id === s.season.id)) {
      const ps = await getStats(env, group, prev.id);
      if (ps?.games.length && ps.players[0]) lastLeader = { season: prev.name, player: localise(ps, c).players[0]! };
    }
  }
  return html(shell(c.htmlLang, c.title(group.name), overview(cx, s, lastLeader), !cx.app, !cx.app && s.games.length && s.players.length ? " w3" : ""), 200, cache);
}

/** GET /s/:slug/all?t= — owner all-time view behind a short-lived signed link. */
export async function allTimeRoute(req: Request, env: Env, slug: string): Promise<Response> {
  const url = new URL(req.url);
  const lang = pickLang(url, req);
  const c = T[lang];
  const token = url.searchParams.get("t");
  const group = await groupBySlug(env, slug);
  if (!group) return notFound(c);
  if (!(await verifyOwnerToken(env.OWNER_VIEW_SECRET, group.slug, group.owner_key_hash, token))) return forbidden(c);
  const raw = await getStats(env, group, "all");
  if (!raw) return notFound(c);
  const s = localise(raw, c);
  const cx: Ctx = { c, lang, g: glyphOf(group.currency), group, app: appFlag(url) };
  return html(shell(c.htmlLang, `${c.all} · ${group.name}`, allTimePage(cx, s, token!), !cx.app), 200, "private, no-store");
}

/** GET /j/:slug and /o/:slug — the key travels in the fragment, which the server never sees or echoes. */
export async function appLinkPage(req: Request, env: Env, slug: string): Promise<Response> {
  const group = await groupBySlug(env, slug);
  if (!group) return notFound(T[pickLang(new URL(req.url), req)]);
  const { en, zh } = APP_LINK;
  const body = `<div class="msg"><h1>${esc(en.h)}</h1><p>${esc(en.p)}</p><hr><h1 lang="zh-CN">${esc(zh.h)}</h1><p lang="zh-CN">${esc(zh.p)}</p></div>`;
  return html(shell("en", "ColorUp", body), 200, PUBLIC, false);
}
