/** Copy for the public web pages. Strings come from the approved mockup (build/season_mockup.html). */
export type Lang = "en" | "zh";

const MON = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
/** 'YYYY-MM-DD' → [month 1-12, day]. */
const md = (d: string): [number, number] => [Number(d.slice(5, 7)), Number(d.slice(8, 10))];

export interface Copy {
  htmlLang: string;
  title: (group: string) => string;
  leader: string;
  hot: string;
  hotv: (name: string, n: number) => string;
  big: string;
  cold: string;
  coldv: (name: string, n: number) => string;
  worst1: string;
  roller: string;
  comeback: string;
  atm: string;
  atmv: (n: string) => string;
  rebuy: string;
  wild: string;
  nw: string;
  nwv: (n: number) => string;
  rebuyv: (n: number) => string;
  /** One-line explanation under each fun-fact tile (wide screens). */
  why: { hot: string; cold: string; big: string; worst: string; roller: string; comeback: string; atm: string; rebuy: string; wild: string; nw: string };
  overview: string;
  games: string;
  since: (d: string) => string;
  moved: string;
  pern: (money: string) => string;
  players: string;
  ppn: (n: number) => string;
  race: string;
  running: string;
  raceHint: string;
  stand: string;
  last5: string;
  ng: (n: number) => string;
  rankline: (r: number, n: number) => string;
  every: string;
  won: (w: number, n: number) => string;
  wr: string;
  avg: string;
  bi: string;
  best: string;
  worst: string;
  streak: string;
  streakv: (s: string) => string;
  recent: string;
  gl: (n: number) => string;
  np: (n: number) => string;
  all: string;
  allLead: string;
  allSub: (seasons: number, games: number) => string;
  sbs: string;
  net: (glyph: string) => string;
  allCol: string;
  day: (d: string) => string;
  mon: (d: string) => string;
  empty: (season: string) => string;
  /** Label for an anonymised player (stats key `anon:N`). */
  anon: (n: string) => string;
  lastLeader: string;
  back: string;
  otherLang: string;
  otherLangLabel: string;
  notFound: string;
  notFoundSub: string;
  forbidden: string;
  forbiddenSub: string;
}

/** English count with a plural "s" when it isn't 1: "1 game", "2 games". */
const pl = (n: number | string, word: string) => `${n} ${word}${Number(n) === 1 ? "" : "s"}`;

export const T: Record<Lang, Copy> = {
  en: {
    htmlLang: "en",
    title: (g) => `The ${g} season scoreboard`,
    leader: "Season leader",
    hot: "Hot streak",
    hotv: (n, c) => `${pl(c, "win")} · ${n}`,
    big: "Biggest night",
    cold: "Cold streak",
    coldv: (n, c) => `${c} ${Number(c) === 1 ? "loss" : "losses"} · ${n}`,
    worst1: "Worst night",
    roller: "Rollercoaster",
    comeback: "Comeback",
    atm: "ATM",
    atmv: (n) => `${n} buy-ins/night`,
    rebuy: "Whale",
    wild: "Wildest night",
    nw: "Harvester",
    nwv: (n) => pl(n, "night"),
    rebuyv: (n) => pl(n, "buy-in"),
    why: {
      hot: "Nights in a row won, still going",
      cold: "Nights in a row lost, still going",
      big: "Most won in a single night",
      worst: "Most lost in a single night",
      roller: "Biggest gap between best and worst night (3+ games)",
      comeback: "Biggest climb back from their season low",
      atm: "Most buy-ins per night on average (3+ games)",
      rebuy: "Most buy-ins over the whole season",
      wild: "The night with the most money changing hands",
      nw: "Most nights as that night's biggest winner",
    },
    overview: "Overview",
    games: "GAMES",
    since: (d) => "since " + d,
    moved: "MONEY MOVED",
    pern: (m) => `avg ${m} a night`,
    players: "PLAYERS",
    ppn: (n) => `avg ${n} a night`,
    race: "The race",
    running: "running total",
    raceHint: "Tap a name or a line to follow a player",
    stand: "Standings",
    last5: "last 5 games",
    ng: (n) => pl(n, "game"),
    rankline: (r, n) => "#" + r + " this season · " + pl(n, "game"),
    every: "Every night",
    won: (w, n) => "won " + w + " of " + n,
    wr: "Win rate",
    avg: "Avg night",
    bi: "Buy-ins",
    best: "Best night",
    worst: "Worst night",
    streak: "Streak",
    streakv: (s) => s || "–",
    recent: "Games",
    gl: (n) => (n === 1 ? "1 buy-in" : n + " buy-ins"),
    np: (n) => pl(n, "player"),
    all: "All-time",
    allLead: "All-time leader",
    allSub: (s, g) => `${pl(s, "season")} · ${pl(g, "game")}`,
    sbs: "Season by season",
    net: (g) => `${g} net`.trim(),
    allCol: "All",
    day: (d) => `${MON[md(d)[0] - 1]} ${md(d)[1]}`,
    mon: (d) => MON[md(d)[0] - 1]!.toUpperCase(),
    empty: (s) => `No games yet in ${s}`,
    anon: (n) => `Player ${n}`,
    lastLeader: "Last season’s leader",
    back: "Back to the season",
    otherLang: "中",
    otherLangLabel: "中文",
    notFound: "Not found",
    notFoundSub: "This scoreboard doesn’t exist or isn’t public.",
    forbidden: "Link expired",
    forbiddenSub: "Open the all-time view again from the ColorUp app.",
  },
  zh: {
    htmlLang: "zh-CN",
    title: (g) => `${g} 赛季记分板`,
    leader: "赛季领先",
    hot: "连胜中",
    hotv: (n, c) => `${c} 连胜 · ${n}`,
    big: "单晚最多",
    cold: "连败中",
    coldv: (n, c) => `${c} 连败 · ${n}`,
    worst1: "单晚最惨",
    roller: "过山车",
    comeback: "逆袭",
    atm: "提款机",
    atmv: (n) => `每晚买入 ${n} 次`,
    rebuy: "氪金大佬",
    wild: "最疯一晚",
    nw: "收割机",
    nwv: (n) => `${n} 晚`,
    rebuyv: (n) => `买入 ${n} 次`,
    why: {
      hot: "当前连续赢钱的局数",
      cold: "当前连续输钱的局数",
      big: "单晚赢得最多",
      worst: "单晚输得最多",
      roller: "最好一晚与最差一晚相差最大（3 局以上）",
      comeback: "从赛季最低点回升最多",
      atm: "平均每晚买入次数最多（3 局以上）",
      rebuy: "整个赛季买入次数最多",
      wild: "全场输赢总额最大的一晚",
      nw: "当晚赢得最多的次数最多",
    },
    overview: "赛季概览",
    games: "局数",
    since: (d) => "自 " + d + " 起",
    moved: "流转金额",
    pern: (m) => `平均每晚 ${m}`,
    players: "玩家",
    ppn: (n) => `平均每晚 ${n} 人`,
    race: "赛季走势",
    running: "累计输赢",
    raceHint: "点名字或线条，单独查看一位玩家",
    stand: "排名",
    last5: "最近 5 局",
    ng: (n) => n + " 局",
    rankline: (r, n) => "本赛季第 " + r + " 名 · " + n + " 局",
    every: "每晚战绩",
    won: (w, n) => n + " 局赢 " + w + " 局",
    wr: "胜率",
    avg: "场均",
    bi: "买入",
    best: "最佳一晚",
    worst: "最差一晚",
    streak: "连续",
    streakv: (s) => (s ? `${s.slice(1)} ${s[0] === "W" ? "连胜" : "连败"}` : "–"),
    recent: "全部牌局",
    gl: (n) => "买入 " + n + " 次",
    np: (n) => n + " 人",
    all: "历史总计",
    allLead: "历史领先",
    allSub: (s, g) => `${s} 个赛季 · ${g} 局`,
    sbs: "各赛季输赢",
    net: (g) => `净输赢 ${g}`.trim(),
    allCol: "总计",
    day: (d) => `${md(d)[0]}月${md(d)[1]}日`,
    mon: (d) => `${md(d)[0]}月`,
    empty: (s) => `${s} 赛季还没有牌局`,
    anon: (n) => `玩家 ${n}`,
    lastLeader: "上赛季领先",
    back: "返回赛季",
    otherLang: "EN",
    otherLangLabel: "English",
    notFound: "未找到",
    notFoundSub: "这个记分板不存在或未公开。",
    forbidden: "链接已过期",
    forbiddenSub: "请在 ColorUp 应用中重新打开历史总计。",
  },
};

/**
 * `lang` query wins. Otherwise Accept-Language with q-values: zh when its best q is > 0 and at least
 * en's best q; on a tie the one listed first wins.
 */
export function pickLang(url: URL, req: Request): Lang {
  const q = url.searchParams.get("lang");
  if (q === "zh" || q === "en") return q;
  const best: Record<Lang, { q: number; pos: number }> = { zh: { q: 0, pos: Infinity }, en: { q: 0, pos: Infinity } };
  (req.headers.get("Accept-Language") ?? "").split(",").forEach((part, pos) => {
    const [tag, ...params] = part.trim().toLowerCase().split(";");
    const lang: Lang | null = tag === "zh" || tag!.startsWith("zh-") ? "zh" : tag === "en" || tag!.startsWith("en-") ? "en" : null;
    if (!lang) return;
    const qp = params.map((x) => x.trim()).find((x) => x.startsWith("q="));
    const qv = qp === undefined ? 1 : Number(qp.slice(2));
    if (!Number.isFinite(qv) || qv <= 0) return;
    if (qv > best[lang].q) best[lang] = { q: qv, pos }; // equal q keeps the earlier entry
  });
  const { zh, en } = best;
  if (zh.q === 0) return "en";
  return zh.q > en.q || (zh.q === en.q && zh.pos < en.pos) ? "zh" : "en";
}

/** Bilingual "open in the app" page copy (shown in both languages at once). */
export const APP_LINK = {
  en: { h: "Open this link in the ColorUp app", p: "This link is meant for the ColorUp app on your phone. Copy this link, then in ColorUp tap Group and paste it." },
  zh: { h: "请在 ColorUp 应用中打开此链接", p: "此链接需要用手机上的 ColorUp 应用打开。请复制此链接，然后在 ColorUp 中点“群组”并粘贴。" },
};
