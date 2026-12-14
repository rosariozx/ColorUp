import { SELF, env } from "cloudflare:test";
import { beforeEach, describe, expect, it } from "vitest";
import { resetRateLimit } from "../src/index";
import { ownerToken } from "../src/page";
import type { GamePayload } from "../src/types";
import { earlierSeasons, gameId, season2027 } from "./fixtures";

const ADMIN = { Authorization: "Bearer test-admin", "Content-Type": "application/json" };

async function mk(slug: string, isPublic = 1, name = "Arrowfest") {
  const r = await SELF.fetch("https://h.test/api/admin/groups", {
    method: "POST",
    headers: ADMIN,
    body: JSON.stringify({ slug, name: "x", currency: "dollar", tz: "Asia/Taipei" }),
  });
  const b = (await r.json()) as any;
  await env.DB.prepare("UPDATE groups SET public = ?, name = ? WHERE slug = ?").bind(isPublic, name, slug).run();
  const row = await env.DB.prepare("SELECT id FROM groups WHERE slug = ?").bind(slug).first<any>();
  return { ...b, id: row.id as string };
}
async function seed(id: string, games: GamePayload[]) {
  for (const p of games)
    await env.DB.prepare(
      "INSERT INTO games (group_id, id, device_id, revision, client_revision, created_at, payload, updated_at) VALUES (?,?,?,?,?,?,?,?)",
    ).bind(id, p.id, "d", 1, 1, Date.parse(p.createdAt), JSON.stringify(p), 0).run();
}
function game(n: number, createdAt: string, rows: [string, number][]): GamePayload {
  return {
    schema: 1, id: gameId(n), code: "X", createdAt, tzOffsetMinutes: 480, clientRevision: 1,
    config: { startingAmount: 50, chipsPerUnit: 100 },
    players: rows.map(([name, c]) => ({ name, buyInCount: 1, remainingChips: 5000 + c, netCents: c })),
  };
}
const page = (path: string, headers: Record<string, string> = {}) => SELF.fetch(`https://h.test${path}`, { headers });
/** Order of first occurrence of each needle after `from`. */
/** The page's only script is the chart's, from this server. */
const onlyChartScript = (html: string) =>
  [...html.matchAll(/<script[^>]*>/g)].every((m) => /^<script src="\/assets\/race\.js\?v=[a-z0-9]+" defer>$/.test(m[0]));
const ordered = (html: string, from: string, needles: string[]) => {
  const start = html.indexOf(from);
  const idx = needles.map((n) => html.indexOf(n, start));
  return idx.every((v) => v > start) && idx.every((v, i) => i === 0 || v > idx[i - 1]!);
};

beforeEach(() => resetRateLimit());

describe("GET /s/:slug overview", () => {
  it("shows leader, awards and standings in net order with security headers", async () => {
    const k = await mk("pg-over");
    await seed(k.id, [...earlierSeasons(), ...season2027()]);
    const r = await page("/s/pg-over?season=2027&lang=en");
    expect(r.status).toBe(200);
    expect(r.headers.get("Content-Type")).toMatch(/^text\/html/);
    expect(r.headers.get("X-Robots-Tag")).toBe("noindex");
    expect(r.headers.get("Cache-Control")).toBe("public, max-age=60");
    const csp = r.headers.get("Content-Security-Policy")!;
    expect(csp).toContain("https://fonts.googleapis.com");
    expect(csp).toContain("https://fonts.gstatic.com");
    expect(csp).not.toContain("script-src *");
    const h = await r.text();
    expect(h).toContain('<meta name="robots" content="noindex">');
    expect(h).toContain("Season leader");
    expect(h).toMatch(/class="m">\+\$128\.00</);
    expect(h).toContain("Hot streak");
    expect(h).toContain("Alice · 2 wins");
    expect(h).toContain("Alice · +$40<");
    expect(h).toContain("Cold streak");
    expect(h).toContain("Leo · 2 losses");
    expect(h).toContain("Worst night");
    expect(h).toContain("Marcus · -$30<");
    expect(h).not.toContain("<small>Most buy-ins</small>");
    // Pairs: hot beside cold, biggest beside worst.
    // A tie spells out every name.
    const tie = await mk("pg-tie");
    await seed(tie.id, [
      game(1, "2027-02-01T12:00:00.000Z", [["Ann", 300], ["Bo", -100], ["Cy", -100], ["Di", -100]]),
      game(2, "2027-02-08T12:00:00.000Z", [["Ann", 300], ["Bo", -100], ["Cy", -100], ["Di", -100]]),
    ]);
    const th = await (await page("/s/pg-tie?season=2027&lang=en")).text();
    expect(th).toContain("Bo, Cy, Di · 2 losses");
    expect(ordered(h, "two", ["Hot streak", "Cold streak", "Biggest night", "Worst night"])).toBe(true);
    expect(h).toContain("The race");
    expect(ordered(h, "Standings", ["Alice", "Sam", "Priya", "Nina", "Marcus", "Leo"])).toBe(true);
    expect(h).toContain("-$109.00");
    expect(h).toContain('href="?season=2026&amp;lang=en"');
    expect(h).toContain('href="?p=sam&amp;season=2027&amp;lang=en"');
    expect(h.match(/<script/g)).toHaveLength(1);
    expect(onlyChartScript(h)).toBe(true);
    expect(csp).toContain("script-src 'self'");
  });
  it("serves the chart script; the page keeps working data for it", async () => {
    const r = await SELF.fetch("https://h.test/assets/race.js?v=x");
    expect(r.status).toBe(200);
    expect(r.headers.get("Content-Type")).toMatch(/^text\/javascript/);
    expect(r.headers.get("X-Content-Type-Options")).toBe("nosniff");
    expect(await r.text()).toContain("data-race");
  });
  it("race chart: money gridlines, labels only top 3 and bottom 3 when crowded", async () => {
    const k = await mk("pg-race");
    const names = Array.from({ length: 12 }, (_, i) => `P${String(i).padStart(2, "0")}`);
    // P00 wins most … P11 loses most; one game, nets sum to zero.
    const nets = names.map((_, i) => (5.5 - i) * 2000);
    await seed(k.id, [game(1, "2027-02-01T12:00:00.000Z", names.map((n, i) => [n, nets[i]!] as [string, number]))]);
    const h = await (await page("/s/pg-race?season=2027&lang=en")).text();
    const svg = h.slice(h.indexOf('aria-label="The race"'), h.indexOf("</svg>", h.indexOf('aria-label="The race"')));
    expect(svg).toContain(">$0<");
    expect(svg).toMatch(/>\+\$\d+</);
    expect(svg).toMatch(/>-\$\d+</);
    const labelled = [...svg.matchAll(/font-weight="600"[^>]*>([^<]+)</g)].map((m) => m[1]!.trim());
    expect(labelled).toEqual(["P00", "P01", "P02", "P09", "P10", "P11"]);
    // Each label carries the player's latest total.
    expect(svg).toMatch(/P00 <tspan[^>]*>\+110<\/tspan>/);
    const texts = [...svg.matchAll(/<text data-k[^>]*>(.*?)<\/text>/g)].map((m) => m[1]!.replace(/<[^>]+>/g, ""));
    expect(texts).toContain("P00 +110");
    expect(svg.match(/class="lk"/g)).toHaveLength(6);
  });
  it("race chart: labels show whole yuan; long totals trim the name harder", async () => {
    const k = await mk("pg-race3");
    await seed(k.id, [game(1, "2027-02-01T12:00:00.000Z", [["Abcdefghij", 1234500], ["Klmnopqrst", -29610], ["Zed", -1204890]])]);
    const h = await (await page("/s/pg-race3?season=2027&lang=en")).text();
    const svg = h.slice(h.indexOf('aria-label="The race"'), h.indexOf("</svg>", h.indexOf('aria-label="The race"')));
    const texts = [...svg.matchAll(/<text data-k[^>]*>(.*?)<\/text>/g)].map((m) => m[1]!.replace(/<[^>]+>/g, ""));
    expect(texts).toContain("Abcde… +12345");
    expect(texts).toContain("Klmnopq… -296");
    expect(await (await page("/assets/race.js")).text()).toContain("trim(p.n,tot.length>5?5:7)");
    expect(await (await page("/assets/race.js")).text()).toMatch(/ArrowDown.*ArrowUp.*Escape/s);
  });
  it("race chart: tied finishers get labels exactly 12 apart", async () => {
    const k = await mk("pg-race2");
    await seed(k.id, [game(1, "2027-02-01T12:00:00.000Z", [["Ann", 1000], ["Bo", 1000], ["Cy", -2000]])]);
    const h = await (await page("/s/pg-race2?season=2027&lang=en")).text();
    const svg = h.slice(h.indexOf('aria-label="The race"'), h.indexOf("</svg>", h.indexOf('aria-label="The race"')));
    const ys = [...svg.matchAll(/<text data-k[^>]* y="([\d.]+)"/g)].map((m) => +m[1]!);
    expect(ys).toHaveLength(3);
    expect(+(ys[1]! - ys[0]!).toFixed(1)).toBe(12);
  });
  it("standings: own last-5 dots and the chip buy-in pill", async () => {
    const k = await mk("pg-dots");
    // Kim plays only games 1, 3 and 6 of six; the other five games are someone else's.
    const gs = [1, 2, 3, 4, 5, 6].map((i) =>
      game(i, `2027-02-0${i}T12:00:00.000Z`, [
        ["Ann", 100],
        ["Bo", -100],
        ...(i === 1 || i === 3 || i === 6 ? ([["Kim", i === 3 ? -500 : 500], ["Lu", i === 3 ? 500 : -500]] as [string, number][]) : []),
      ]),
    );
    await seed(k.id, gs);
    const h = await (await page("/s/pg-dots?season=2027&lang=en")).text();
    const row = h.slice(h.indexOf('href="?p=kim'), h.indexOf("</a>", h.indexOf('href="?p=kim')));
    expect(row.match(/<span class="form">(.*?)<\/span>/)![1]).toBe('<i class="w"></i><i class="l"></i><i class="w"></i>');
    expect(row).toContain('<svg class="cm"');
    expect(h).toContain('class="leg"><svg class="cm"');
  });
  it("zh labels via lang and via Accept-Language", async () => {
    const k = await mk("pg-zh");
    await seed(k.id, season2027());
    for (const r of [
      await page("/s/pg-zh?season=2027&lang=zh"),
      await page("/s/pg-zh?season=2027", { "Accept-Language": "zh-CN,zh;q=0.9,en;q=0.8" }),
    ]) {
      const h = await r.text();
      expect(h).toContain('lang="zh-CN"');
      for (const s of ["赛季领先", "排名", "赛季走势", "最近 5 局", "1月3日"]) expect(h).toContain(s);
    }
    const isZh = async (al: string) =>
      (await (await page("/s/pg-zh?season=2027", { "Accept-Language": al })).text()).includes("赛季走势");
    expect(await isZh("en-US,zh;q=0.5")).toBe(false);
    expect(await isZh("en;q=0.5,zh-TW;q=0.8")).toBe(true);
    expect(await isZh("fr,zh;q=0.9,en;q=0.7")).toBe(true);
    expect(await isZh("zh;q=0.6,en;q=0.6")).toBe(true); // tie → first listed
    expect(await isZh("en;q=0.6,zh;q=0.6")).toBe(false);
    expect(await isZh("zh;q=0,en")).toBe(false);
    expect(await isZh("de")).toBe(false);
  });
  it("unknown season, missing group and private group are 404 pages", async () => {
    const k = await mk("pg-priv", 0);
    await seed(k.id, season2027());
    for (const p of ["/s/pg-priv", "/s/pg-nope", "/s/pg-priv?season=1999"]) {
      const r = await page(p);
      expect(r.status).toBe(404);
      expect(r.headers.get("Cache-Control")).toBe("no-store");
      expect(r.headers.get("X-Robots-Tag")).toBe("noindex");
      expect(await r.text()).toContain("noindex");
    }
    await mk("pg-pub404");
    expect((await page("/s/pg-pub404?season=cur:2026-01-01")).status).toBe(404);
  });
  it("escapes user-supplied strings", async () => {
    const k = await mk("pg-esc", 1, `<script>alert(1)</script>`);
    await seed(k.id, [
      game(1, "2027-02-01T12:00:00.000Z", [[`<script>x</script>`, 500], [`a"b'c`, -500]]),
      game(2, "2027-02-08T12:00:00.000Z", [[`<script>x</script>`, 500], [`a"b'c`, -500]]),
    ]);
    const h = await (await page("/s/pg-esc?season=2027&lang=en")).text();
    expect(onlyChartScript(h)).toBe(true);
    expect(h).toContain("&lt;script&gt;alert(1)&lt;/script&gt;");
    expect(h).toContain("&lt;script&gt;x&lt;/script&gt;");
    expect(h).not.toContain(`a"b'c`);
    expect(h).toContain("a&quot;b&#39;c");
    await env.DB.prepare("INSERT INTO seasons (group_id, name, starts_on) VALUES (?, ?, '2027-02-05')")
      .bind(k.id, `<script>s</script>"x`).run();
    await env.DB.prepare("UPDATE groups SET version = version + 1 WHERE id = ?").bind(k.id).run();
    const h2 = await (await page("/s/pg-esc?season=2027&lang=en")).text();
    expect(onlyChartScript(h2)).toBe(true);
    expect(h2).toContain("&lt;script&gt;s&lt;/script&gt;&quot;x");
    const sid = (await env.DB.prepare("SELECT id FROM seasons WHERE group_id = ?").bind(k.id).first<any>()).id;
    const h3 = await (await page(`/s/pg-esc?season=m${sid}&lang=en`)).text();
    expect(onlyChartScript(h3)).toBe(true);
    expect(h3).toContain("&lt;script&gt;s&lt;/script&gt;&quot;x");
  });
  it("empty season shows the message and last season's leader", async () => {
    const k = await mk("pg-empty");
    await seed(k.id, [earlierSeasons()[0]!]);
    const r = await page("/s/pg-empty?season=2026&lang=en");
    expect(r.status).toBe(200);
    const h = await r.text();
    expect(h).toContain("No games yet in 2026");
    expect(h).toContain("Last season’s leader");
    expect(h).toContain("Alice");
    expect(h).not.toContain("Standings");
    const zh = await (await page("/s/pg-empty?season=2026&lang=zh")).text();
    expect(zh).toContain("2026 赛季还没有牌局");
    const none = await (await page("/s/pg-empty?season=2025&lang=en")).text();
    expect(none).not.toContain("Last season");
  });
  it("one-game season has no awards row", async () => {
    const k = await mk("pg-one");
    await seed(k.id, earlierSeasons());
    const h = await (await page("/s/pg-one?season=2025&lang=en")).text();
    expect(h).toContain("Standings");
    expect(h).toContain("Season leader");
    for (const s of ["Hot streak", "Cold streak", "Biggest night", "Worst night"]) expect(h).not.toContain(s);
  });
  it("long and CJK names carry the ellipsis class", async () => {
    const long = "Bartholomew Montgomery-Fitzgerald the Third";
    const cjk = "王小明的超级长名字测试";
    const k = await mk("pg-ell", 1, "一个非常非常长的群组名称用于测试省略号效果");
    await seed(k.id, [game(1, "2027-02-01T12:00:00.000Z", [[long, 500], [cjk, -500]])]);
    const h = await (await page("/s/pg-ell?season=2027&lang=en")).text();
    expect(h).toContain(`<span class="ell">${long}</span>`);
    expect(h).toContain(`<span class="ell">${cjk}</span>`);
    expect(h).toMatch(/<h2 class="ell">一个非常/);
  });
});

describe("GET /s/:slug?p=", () => {
  it("player page bars and stats", async () => {
    const k = await mk("pg-player");
    await seed(k.id, season2027());
    const r = await page("/s/pg-player?season=2027&p=sam&lang=en");
    expect(r.status).toBe(200);
    const h = await r.text();
    expect(h).toContain("#2 this season · 12 games");
    expect(h).toContain("Every night");
    expect(h).toContain("won 8 of 12");
    expect(h.match(/<rect class="b /g)).toHaveLength(12);
    expect(h).toContain(">67%<");
    expect(h).toContain(">+$92.00<");
    expect(h).toContain(">+$7.67<"); // avg 9200/12
    expect(h).toContain(">13<");
    expect(h).toContain(">+$25.00<");
    expect(h).toContain(">-$15.00<");
    expect(h).toContain(">W1<");
    expect(h).toContain(">Games<");
    // Every game this player played is listed, not just five.
    expect(h.match(/class="gl"/g)).toHaveLength(12);
    expect(h).toContain("Mar 21");
    expect(h).toContain("1 buy-in <span");
    expect(h).not.toContain("1 buy-ins");
    const m = await (await page("/s/pg-player?season=2027&p=marcus&lang=en")).text();
    expect(m).toContain("2 buy-ins <span");
    expect(h).toContain('href="?season=2027&amp;lang=en"');
    // Alice missed one game: a gap marker instead of a bar.
    const a = await (await page("/s/pg-player?season=2027&p=alice&lang=zh")).text();
    expect(a.match(/<rect class="b /g)).toHaveLength(11);
    // Every bar carries its number, and the axis has money gridlines.
    expect(a.match(/class="bl /g)).toHaveLength(11);
    expect(a).toContain(">$0<");
    expect(a).toContain("每晚战绩");
    expect(a).toContain("11 局赢 8 局");
    expect(a).toContain("2 连胜");
    expect(a.match(/class="gl"/g)).toHaveLength(11);
    expect(a).toContain("全部牌局");
    expect(a).toContain("<small>连续</small>");
    expect(a).not.toContain("<small>连胜</small>");
  });
  it("wide layout: three columns, six extra tiles, off in the app viewer", async () => {
    const k = await mk("pg-wide");
    await seed(k.id, [...earlierSeasons(), ...season2027()]);
    const h = await (await page("/s/pg-wide?season=2027&lang=en")).text();
    expect(h).toContain('<main class="page wide w3">');
    expect(ordered(h, '<div class="body cols">', ['class="col-l"', 'class="col-m"', 'class="col-r"'])).toBe(true);
    expect(h).toContain("@media (min-width:1100px)");
    expect(h).toContain(".wide .col-r>.card,.wide .pr>.card{overflow-y:auto");
    const en = ["Rollercoaster", "ATM", "Whale", "Wildest night", "Harvester"];
    for (const l of en) expect(h).toMatch(new RegExp(`class="card aw xt"><i[^>]*>[^<]*</i><div><small>${l}</small>`));
    expect(h).not.toContain("Comeback");
    // Wildest night: the night with the most buy-ins, and how many people played.
    expect(h).toMatch(/Wildest night<\/small><b class="ell">[^<]* · \d+ buy-ins · \d+ players<\/b>/);
    expect(h).toMatch(/<i[^>]*>🎰<\/i><div><small>Wildest night/);
    expect(h).not.toMatch(/📈|🌪/);
    expect(h).toMatch(/ATM<\/small>.*? · \d+\.\d buy-ins\/night/);
    // Every tile carries a one-line explanation; ties spell out every name.
    expect(h).toContain("<em>Most buy-ins per night on average (3+ games)</em>");
    expect(h).not.toMatch(/<b class="ell">[^<]* \+\d+ /);
    const zh = await (await page("/s/pg-wide?season=2027&lang=zh")).text();
    expect(zh).toMatch(/每晚买入 \d+\.\d 次/);
    expect(zh).toContain('<div class="sec ov"><h3>赛季概览</h3>');
    for (const l of ["过山车", "提款机", "氪金大佬", "最疯一晚", "收割机"]) expect(zh).toContain(`<small>${l}</small>`);
    const app = await (await page("/s/pg-wide?season=2027&lang=en&app=1")).text();
    expect(app).toContain('<main class="page">');
    expect(app).not.toContain('page wide');
    // A wider-canvas chart for wide screens (small text, more labels); never in the app.
    expect(h).toContain('class="card race rp"');
    expect(h).toMatch(/class="card race rw"[^>]*><svg viewBox="0 0 600 560"/);
    expect(app).not.toContain('race rw');
  });
  it("wide player page: two columns, games list in the right one, off in the app viewer", async () => {
    const k = await mk("pg-wide-p");
    await seed(k.id, season2027());
    const h = await (await page("/s/pg-wide-p?season=2027&p=sam&lang=en")).text();
    expect(h).toContain('<main class="page wide">');
    expect(h).toContain('<div class="body pp">');
    expect(ordered(h, '<div class="body pp">', ['class="pl"', 'class="pr"'])).toBe(true);
    const pr = h.slice(h.indexOf('class="pr"'));
    expect(pr.match(/class="gl"/g)).toHaveLength(12);
    expect(h.slice(0, h.indexOf('class="pr"'))).not.toContain('class="gl"');
    const app = await (await page("/s/pg-wide-p?season=2027&p=sam&lang=en&app=1")).text();
    expect(app).toContain('<main class="page">');
    expect(app).not.toContain("page wide");
  });
  it("an anonymised winner of a new tile shows the localised label", async () => {
    const k = await mk("pg-wide-anon");
    await seed(k.id, season2027());
    // Winners of the new tiles in the fixture: Alice, Marcus, Priya.
    for (const key of ["alice", "marcus", "priya"])
      await env.DB.prepare("INSERT INTO hidden_players (group_id, key, mode) VALUES (?, ?, 'anonymise')").bind(k.id, key).run();
    const zh = await (await page("/s/pg-wide-anon?season=2027&lang=zh")).text();
    expect(zh).toContain("玩家 ");
    expect(zh).not.toContain("Player ");
    expect(zh).toMatch(/<small>提款机<\/small><b class="ell">玩家 \d+ · /);
    const en = await (await page("/s/pg-wide-anon?season=2027&lang=en")).text();
    expect(en).toMatch(/<small>ATM<\/small><b class="ell">Player \d+ · /);
    expect(en).not.toContain("玩家");
  });
  it("unknown player is a 404 page; anonymised keys are url-encoded", async () => {
    const k = await mk("pg-anon");
    await seed(k.id, season2027());
    await env.DB.prepare("INSERT INTO hidden_players (group_id, key, mode) VALUES (?, 'leo', 'anonymise')").bind(k.id).run();
    const r = await page("/s/pg-anon?season=2027&p=nobody");
    expect(r.status).toBe(404);
    expect(r.headers.get("Cache-Control")).toBe("no-store");
    const h = await (await page("/s/pg-anon?season=2027&lang=en")).text();
    expect(h).toContain("Player 1");
    expect(h).not.toContain("Leo");
    expect(h).toContain("?p=anon%3A1&amp;season=2027");
    expect((await page("/s/pg-anon?season=2027&p=anon%3A1")).status).toBe(200);
    expect((await page("/s/pg-anon?season=2027&p=leo")).status).toBe(404);
    const zh = await (await page("/s/pg-anon?season=2027&lang=zh")).text();
    expect(zh).toContain("玩家 1");
    expect(zh).not.toContain("Player 1");
    const zp = await (await page("/s/pg-anon?season=2027&p=anon%3A1&lang=zh")).text();
    expect(zp).toContain("玩家 1");
    expect(zp).not.toContain("Player 1");
    // The JSON keeps the stable English label for the app.
    const j = (await (await SELF.fetch("https://h.test/api/g/pg-anon/stats?season=2027")).json()) as any;
    expect(j.players.map((p: any) => p.name)).toContain("Player 1");
  });
});

describe("owner all-time view", () => {
  const post = (slug: string, key?: string) =>
    SELF.fetch(`https://h.test/api/g/${slug}/owner-view`, {
      method: "POST",
      headers: key ? { Authorization: `Bearer ${key}` } : {},
    });
  it("owner key mints a working URL; others cannot", async () => {
    const k = await mk("pg-own", 0);
    await seed(k.id, [...earlierSeasons(), ...season2027()]);
    expect((await post("pg-own")).status).toBe(401);
    expect((await post("pg-own", k.groupKey)).status).toBe(403);
    expect((await post("pg-nobody", k.ownerKey)).status).toBe(404);
    const r = await post("pg-own", k.ownerKey);
    expect(r.status).toBe(200);
    const { url } = (await r.json()) as any;
    expect(url).toMatch(/^https:\/\/h\.test\/s\/pg-own\/all\?t=[A-Za-z0-9_-]{43}\.\d+$/);
    const v = await SELF.fetch(url, { headers: { "Accept-Language": "en" } });
    expect(v.status).toBe(200);
    expect(v.headers.get("Cache-Control")).toBe("private, no-store");
    expect(v.headers.get("X-Robots-Tag")).toBe("noindex");
    const h = await v.text();
    expect(h).toContain("All-time leader");
    expect(h).toContain("3 seasons · 14 games");
    expect(h).toContain("Season by season");
    expect(h).toContain("+$428.00");
    expect(ordered(h, "Season by season", ["2025", "2026", "2027"])).toBe(true);
    const zh = await (await SELF.fetch(url + "&lang=zh")).text();
    expect(zh).toContain("历史领先");
    expect(zh).toContain("各赛季输赢");
  });
  it("rotating the owner key kills outstanding links", async () => {
    const k = await mk("pg-rot");
    const { url } = (await (await post("pg-rot", k.ownerKey)).json()) as any;
    expect((await SELF.fetch(url)).status).toBe(200);
    const rot = await SELF.fetch("https://h.test/api/admin/groups/pg-rot/owner-key", { method: "POST", headers: ADMIN });
    expect(rot.status).toBe(200);
    expect((await SELF.fetch(url)).status).toBe(403);
  });
  it("filters removed and anonymised players; zero cells show 0", async () => {
    const k = await mk("pg-hide");
    await seed(k.id, [...earlierSeasons(), ...season2027()]);
    await env.DB.prepare("INSERT INTO hidden_players (group_id, key, mode) VALUES (?, 'leo', 'remove'), (?, 'priya', 'anonymise')")
      .bind(k.id, k.id).run();
    const { url } = (await (await post("pg-hide", k.ownerKey)).json()) as any;
    const h = await (await SELF.fetch(url + "&lang=en")).text();
    expect(h).toContain("Alice");
    expect(h).toContain("Player 1");
    expect(h).not.toMatch(/Leo|Priya|priya|leo/);
    const zh = await (await SELF.fetch(url + "&lang=zh")).text();
    expect(zh).toContain("玩家 1");
    expect(zh).not.toContain("Player 1");
    // Nina's 2025 and 2026 nets are 0.
    expect(h).toContain('">0</td>');
    expect(h).not.toContain(">+0<");
  });
  it("rejects expired, forged, other-slug and missing tokens", async () => {
    await mk("pg-tok");
    const hash = (await env.DB.prepare("SELECT owner_key_hash h FROM groups WHERE slug='pg-tok'").first<any>()).h as string;
    const secret = env.OWNER_VIEW_SECRET;
    const now = Math.floor(Date.now() / 1000);
    const expired = await ownerToken(secret, "pg-tok", hash, now - 1);
    const other = await ownerToken(secret, "pg-other", hash, now + 600);
    const farFuture = await ownerToken(secret, "pg-tok", hash, now + 86400);
    const good = await ownerToken(secret, "pg-tok", hash, now + 600);
    const forged = (good[0] === "A" ? "B" : "A") + good.slice(1);
    const oldHash = await ownerToken(secret, "pg-tok", "0".repeat(64), now + 600);
    const wrongKey = await ownerToken("not-the-secret", "pg-tok", hash, now + 600);
    const extended = good.replace(/\.\d+$/, `.${now + 700}`);
    for (const t of [expired, other, farFuture, forged, wrongKey, oldHash, extended, "", "garbage", "a.b"]) {
      const r = await page(`/s/pg-tok/all?t=${encodeURIComponent(t)}`);
      expect(r.status, t).toBe(403);
      expect(r.headers.get("Cache-Control")).toBe("no-store");
    }
    expect((await page("/s/pg-tok/all")).status).toBe(403);
    expect((await page(`/s/pg-tok/all?t=${good}`)).status).toBe(200);
  });
});

describe("app=1 in-app viewer flag", () => {
  /** Every in-page link (query-only or /s/ path) in the HTML. */
  const links = (h: string) => [...h.matchAll(/href="([^"]*)"/g)].map((m) => m[1]!).filter((x) => x.startsWith("?") || x.startsWith("/s/"));
  const post = (slug: string, key: string) =>
    SELF.fetch(`https://h.test/api/g/${slug}/owner-view`, { method: "POST", headers: { Authorization: `Bearer ${key}` } });

  it("overview drops the title bar and language link; every link keeps app=1", async () => {
    const k = await mk("pg-app");
    await seed(k.id, [...earlierSeasons(), ...season2027()]);
    const h = await (await page("/s/pg-app?season=2027&lang=en&app=1")).text();
    expect(h).not.toContain('class="bar"');
    expect(h).not.toContain("lang=zh");
    expect(h).toContain("Season leader");
    const ls = links(h);
    expect(ls.length).toBeGreaterThan(6);
    for (const l of ls) expect(l, l).toContain("app=1");
    expect(h).toContain('href="?season=2026&amp;lang=en&amp;app=1"');
    expect(h).toContain('href="?p=sam&amp;season=2027&amp;lang=en&amp;app=1"');
    // Empty season still drops the bar.
    const e = await (await page("/s/pg-app?season=2028&lang=en&app=1")).text();
    expect(e).not.toContain('class="bar"');
  });

  it("player page: no in-page back link (the app's back steps back) and no language link", async () => {
    const k = await mk("pg-app-p");
    await seed(k.id, season2027());
    const h = await (await page("/s/pg-app-p?season=2027&p=sam&lang=en&app=1")).text();
    expect(h).toContain('<span class="back"><span class="ell">Sam</span></span>');
    expect(h).not.toContain('<a class="back"');
    // A plain browser still gets the link.
    const web = await (await page("/s/pg-app-p?season=2027&p=sam&lang=en")).text();
    expect(web).toContain('<a class="back" href="?season=2027&amp;lang=en"');
    expect(h).not.toContain("lang=zh");
    expect(h).not.toContain('<a class="ib"');
    for (const l of links(h)) expect(l, l).toContain("app=1");
  });

  it("all-time drops the bar; public season chips keep app=1", async () => {
    const k = await mk("pg-app-all");
    await seed(k.id, [...earlierSeasons(), ...season2027()]);
    const { url } = (await (await post("pg-app-all", k.ownerKey)).json()) as any;
    const h = await (await SELF.fetch(url + "&lang=en&app=1")).text();
    expect(h).toContain("All-time leader");
    expect(h).not.toContain('class="bar"');
    expect(h).not.toContain("lang=zh");
    const ls = links(h);
    expect(ls.length).toBe(3);
    for (const l of ls) expect(l, l).toMatch(/^\/s\/pg-app-all\?season=\d{4}&amp;lang=en&amp;app=1$/);
  });

  it("without app=1 the pages are unchanged (bar present, no app=1 anywhere)", async () => {
    const k = await mk("pg-noapp");
    await seed(k.id, [...earlierSeasons(), ...season2027()]);
    const { url } = (await (await post("pg-noapp", k.ownerKey)).json()) as any;
    for (const p of ["/s/pg-noapp?season=2027&lang=en", "/s/pg-noapp?season=2027&p=sam&lang=en", "/s/pg-noapp?season=2027&lang=en&app=0"]) {
      const h = await (await page(p)).text();
      expect(h, p).toContain('class="bar"');
      expect(h, p).toContain("lang=zh");
      expect(h, p).not.toContain("app=");
    }
    const a = await (await SELF.fetch(url + "&lang=en")).text();
    expect(a).toContain('class="bar"');
    expect(a).not.toContain("app=");
  });

  it("app=1 pages are not cached (Refresh shows fresh data); others keep max-age=60", async () => {
    const k = await mk("pg-app-cc");
    await seed(k.id, season2027());
    for (const p of ["/s/pg-app-cc?season=2027&lang=en&app=1", "/s/pg-app-cc?season=2027&p=sam&lang=en&app=1"]) {
      expect((await page(p)).headers.get("Cache-Control"), p).toBe("no-store");
    }
    for (const p of ["/s/pg-app-cc?season=2027&lang=en", "/s/pg-app-cc?season=2027&p=sam&lang=en"]) {
      expect((await page(p)).headers.get("Cache-Control"), p).toBe("public, max-age=60");
    }
  });

  it("the flag is render-only: alternating requests do not leak through the stats cache", async () => {
    const k = await mk("pg-app-cache");
    await seed(k.id, season2027());
    const a = await (await page("/s/pg-app-cache?season=2027&lang=en&app=1")).text();
    const b = await (await page("/s/pg-app-cache?season=2027&lang=en")).text();
    const c = await (await page("/s/pg-app-cache?season=2027&lang=en&app=1")).text();
    expect(a).toBe(c);
    expect(a).not.toContain('class="bar"');
    expect(b).toContain('class="bar"');
    expect(b).not.toContain("app=");
  });
});

describe("app-link pages", () => {
  it("/j and /o show the bilingual open-in-app page; missing group 404", async () => {
    await mk("pg-link", 0);
    for (const p of ["/j/pg-link", "/o/pg-link"]) {
      const r = await page(p);
      expect(r.status).toBe(200);
      expect(r.headers.get("X-Robots-Tag")).toBe("noindex");
      const h = await r.text();
      expect(h).toContain("Open this link in the ColorUp app");
      expect(h).toContain("请在 ColorUp 应用中打开此链接");
      expect(h).not.toContain("<script");
      expect(h).toContain("Copy this link, then in ColorUp tap Group and paste it.");
      expect(h).toContain("请复制此链接，然后在 ColorUp 中点“群组”并粘贴。");
    }
    expect((await page("/j/pg-missing")).status).toBe(404);
  });
});

describe("local seed", () => {
  it("seed-local.sql loads and renders the Arrowfest 2027 season", async () => {
    const sql = (await import("../scripts/seed-local.sql?raw")).default as string;
    const stmts = sql.split("\n").filter((l) => l.trim() && !l.startsWith("--"));
    for (const s of stmts) await env.DB.prepare(s).run();
    const h = await (await page("/s/arrowfest-sbsz?season=2027&lang=en")).text();
    expect(h).toContain("Arrowfest");
    expect(h).toMatch(/class="m">\+\$128\.00</);
    expect(h).toContain('href="?season=2025&amp;lang=en"');
  });
});

describe("English counts", () => {
  it("say 1 game / 1 win / 1 player, and plural otherwise", async () => {
    const { T } = await import("../src/i18n");
    const en = T.en;
    expect(en.ng(1)).toBe("1 game");
    expect(en.ng(2)).toBe("2 games");
    expect(en.hotv("KK", 1)).toBe("KK · 1 win");
    expect(en.hotv("KK", 3)).toBe("KK · 3 wins");
    expect(en.np(1)).toBe("1 player");
    expect(en.rankline(1, 1)).toBe("#1 this season · 1 game");
    expect(en.allSub(1, 1)).toBe("1 season · 1 game");
    expect(en.allSub(3, 14)).toBe("3 seasons · 14 games");
  });
});

describe("small phones", () => {
  it("the page scales down at 360 px and narrower", async () => {
    const k = await mk("pg-small");
    await seed(k.id, season2027());
    const h = await (await page("/s/pg-small?season=2027&lang=en")).text();
    expect(h).toContain("@media (max-width:360px){.page{zoom:.88}}");
  });
});
