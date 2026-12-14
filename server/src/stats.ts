import { roleFor } from "./auth";
import { cachedJson, statsCacheKey } from "./cache";
import { playerKey } from "./names";
import { currentSeason, localDate, seasonOf, seasonsFor, todayIn, type ManualSeason, type Season } from "./seasons";
import type { Env, GamePayload, GroupRow } from "./types";

export const PALETTE = ["#5B5BD6", "#0E9F9B", "#D97706", "#DB2777", "#0284C7", "#7C3AED", "#65A30D", "#DC2626"];

export interface AliasRow { from_key: string; to_key: string }
export interface HiddenRow { key: string; mode: "remove" | "anonymise" }

export interface StatsPlayer {
  key: string;
  name: string;
  color: string;
  games: number;
  netCents: number;
  buyIns: number;
  wins: number;
  bestCents: number;
  worstCents: number;
  streak: string;
  last5: number[];
  perGame: (number | null)[];
  cumulative: (number | null)[];
}

export interface Stats {
  group?: { name: string; slug: string; public: boolean; currency: string };
  season: { id: string; name: string; startsOn?: string };
  seasons: { id: string; name: string }[];
  currency: string;
  games: { id: string; date: string; players: { key: string; name: string; netCents: number; buyIns: number }[] }[];
  totals: { games: number; movedCents: number; avgPlayers: number };
  players: StatsPlayer[];
  awards: {
    hotStreak: { names: string[]; keys: string[]; count: number } | null;
    biggestNight: { names: string[]; keys: string[]; cents: number } | null;
    /** Longest current losing run (at least 2). */
    coldStreak: { names: string[]; keys: string[]; count: number } | null;
    /** Biggest single-night loss; cents is negative. */
    worstNight: { names: string[]; keys: string[]; cents: number } | null;
    /** Widest best-to-worst swing (players with at least 3 games). */
    rollercoaster: { names: string[]; keys: string[]; cents: number } | null;
    /** Biggest climb from a season low below zero to the current net. */
    comeback: { names: string[]; keys: string[]; cents: number } | null;
    /** Most buy-ins per night (players with at least 3 games); perNight has 1 decimal. */
    atm: { names: string[]; keys: string[]; perNight: number } | null;
    /** Most buy-ins in total. */
    rebuyKing: { names: string[]; keys: string[]; count: number } | null;
    /** The game where the most money changed hands. */
    wildestNight: { date: string; cents: number } | null;
    /** Most nights finishing top of the table (at least 2). */
    nightWinner: { names: string[]; keys: string[]; count: number } | null;
  };
  bySeason?: { id: string; name: string; nets: Record<string, number> }[];
}

interface Appearance { gameIdx: number; netCents: number; buyIns: number }
interface Resolved {
  key: string;
  name: string;
  appearances: Appearance[]; // chronological
}

const streakOf = (nets: number[]): string => {
  const last = nets[nets.length - 1];
  if (last === undefined || last === 0) return "";
  const sign = last > 0;
  let n = 0;
  for (let i = nets.length - 1; i >= 0 && nets[i]! !== 0 && nets[i]! > 0 === sign; i--) n++;
  return `${sign ? "W" : "L"}${n}`;
};

/** Players with the maximum value (> 0), in standings order; null when nobody qualifies. */
function top(players: StatsPlayer[], val: (p: StatsPlayer) => number, min = 1) {
  let best = 0;
  for (const p of players) best = Math.max(best, val(p));
  if (best < min) return null;
  const winners = players.filter((p) => val(p) === best);
  return { value: best, names: winners.map((p) => p.name), keys: winners.map((p) => p.key) };
}

export const byCreated = (a: GamePayload, b: GamePayload) =>
  Date.parse(a.createdAt) - Date.parse(b.createdAt) || a.id.localeCompare(b.id);

/**
 * How players are named and coloured across the group: aliases applied, hidden rows applied
 * ('remove' beats 'anonymise'), anonymised players as opaque `anon:N` keys, newest spelling
 * per key, and colour slots (ruling R11). Numbering, spellings and colours come from [allGames]
 * (the live history); [extra] games (e.g. removed ones) only add what the history lacks, so
 * they never shift anything the scoreboard shows.
 */
export function playerNames(
  allGames: GamePayload[],
  aliases: AliasRow[],
  hidden: HiddenRow[],
  extra: GamePayload[] = [],
) {
  const alias = new Map(aliases.map((a) => [a.from_key, a.to_key]));
  // A hidden row applies to the key it resolves to today; 'remove' beats 'anonymise'.
  const hide = new Map<string, "remove" | "anonymise">();
  for (const h of hidden) {
    const k = alias.get(h.key) ?? h.key;
    if (hide.get(k) !== "remove") hide.set(k, h.mode);
  }
  const realKey = (name: string) => {
    const k = playerKey(name);
    return alias.get(k) ?? k;
  };
  const ordered = [...allGames].sort(byCreated);
  const everything = [...ordered, ...[...extra].sort(byCreated)];

  // Stable "Player N" numbering (key `anon:N`; the public page localises the label) by first appearance.
  const anon = new Map<string, number>();
  for (const g of everything)
    for (const p of g.players) {
      const k = realKey(p.name);
      if (hide.get(k) === "anonymise" && !anon.has(k)) anon.set(k, anon.size + 1);
    }
  // Anonymised players get an opaque key everywhere so nothing derived from the real name leaks.
  const resolve = (name: string) => {
    const k = realKey(name);
    const n = anon.get(k);
    return n ? `anon:${n}` : k;
  };
  const isRemoved = (name: string) => hide.get(realKey(name)) === "remove";

  // Newest spelling per key across the history; extra games only fill gaps.
  const newest = new Map<string, string>();
  for (const g of ordered) for (const p of g.players) newest.set(resolve(p.name), p.name);
  for (const g of extra) for (const p of g.players) if (!newest.has(resolve(p.name))) newest.set(resolve(p.name), p.name);
  const displayName = (k: string) => (k.startsWith("anon:") ? `Player ${k.slice(5)}` : newest.get(k) ?? k);

  // Ruling R11: colour slot = order of first appearance across the whole history (oldest game first,
  // payload order within a game), cycling the palette. Removed players take no slot.
  const slot = new Map<string, number>();
  for (const g of everything)
    for (const p of g.players) {
      if (isRemoved(p.name)) continue;
      const out = resolve(p.name);
      if (!slot.has(out)) slot.set(out, slot.size);
    }
  const colorOf = (k: string) => PALETTE[(slot.get(k) ?? 0) % PALETTE.length]!;

  return { ordered, realKey, resolve, isRemoved, displayName, colorOf, hasSlot: (k: string) => slot.has(k) };
}

/**
 * The scoreboard colour of every player, keyed by real (alias-resolved) key; removed players
 * take no slot and get none here.
 */
export function playerColours(allGames: GamePayload[], aliases: AliasRow[], hidden: HiddenRow[]): Map<string, string> {
  const n = playerNames(allGames, aliases, hidden);
  const byReal = new Map<string, string>();
  for (const g of n.ordered)
    for (const p of g.players) {
      if (n.isRemoved(p.name)) continue;
      byReal.set(n.realKey(p.name), n.colorOf(n.resolve(p.name)));
    }
  return byReal;
}

export function computeStats(
  allGames: GamePayload[],
  seasonId: string,
  seasons: Season[],
  aliases: AliasRow[],
  hidden: HiddenRow[],
  currency: string,
): Stats {
  const { ordered, resolve, isRemoved, displayName, colorOf } = playerNames(allGames, aliases, hidden);

  const all = seasonId === "all";
  const inScope = ordered.filter((g) => all || seasonOf(g, seasons) === seasonId);

  const byKey = new Map<string, Resolved>();
  const games: Stats["games"] = [];
  inScope.forEach((g, gameIdx) => {
    const merged = new Map<string, { netCents: number; buyIns: number }>();
    for (const p of g.players) {
      if (isRemoved(p.name)) continue;
      const k = resolve(p.name);
      const m = merged.get(k) ?? { netCents: 0, buyIns: 0 };
      m.netCents += p.netCents;
      m.buyIns += p.buyInCount;
      merged.set(k, m);
    }
    games.push({
      id: g.id,
      date: localDate(g),
      players: [...merged].map(([key, m]) => ({ key, name: displayName(key), ...m })),
    });
    for (const [key, m] of merged) {
      let r = byKey.get(key);
      if (!r) byKey.set(key, (r = { key, name: displayName(key), appearances: [] }));
      r.appearances.push({ gameIdx, ...m });
    }
  });

  const players: StatsPlayer[] = [...byKey.values()].map((r) => {
    const nets = r.appearances.map((a) => a.netCents);
    const perGame: (number | null)[] = games.map(() => null);
    for (const a of r.appearances) perGame[a.gameIdx] = a.netCents;
    let run = 0;
    let started = false;
    const cumulative = perGame.map((v) => {
      if (v !== null) {
        run += v;
        started = true;
      }
      return started ? run : null;
    });
    return {
      key: r.key,
      name: r.name,
      color: colorOf(r.key),
      games: nets.length,
      netCents: run,
      buyIns: r.appearances.reduce((s, a) => s + a.buyIns, 0),
      wins: nets.filter((n) => n > 0).length,
      bestCents: Math.max(...nets),
      worstCents: Math.min(...nets),
      streak: streakOf(nets),
      last5: nets.slice(-5),
      perGame,
      cumulative,
    };
  });
  players.sort((a, b) => b.netCents - a.netCents || a.name.localeCompare(b.name));

  const hot = top(
    players,
    (p) => (p.streak.startsWith("W") ? Number(p.streak.slice(1)) : 0),
    2,
  );
  const night = top(players, (p) => p.bestCents);
  const cold = top(
    players,
    (p) => (p.streak.startsWith("L") ? Number(p.streak.slice(1)) : 0),
    2,
  );
  const ouch = top(players, (p) => -p.worstCents);
  const coaster = top(players, (p) => (p.games >= 3 ? p.bestCents - p.worstCents : 0));
  const comeback = top(players, (p) => {
    const low = Math.min(...p.cumulative.filter((v): v is number => v !== null));
    return low < 0 ? p.netCents - low : 0;
  });
  const atm = top(players, (p) => (p.games >= 3 ? Math.round((p.buyIns / p.games) * 10) / 10 : 0), 0.1);
  const rebuy = top(players, (p) => p.buyIns);
  let wild: { date: string; cents: number } | null = null;
  const wins = new Map<string, number>();
  for (const gm of games) {
    const moved = gm.players.reduce((t, p) => t + Math.max(0, p.netCents), 0);
    if (moved > 0 && (!wild || moved > wild.cents)) wild = { date: gm.date, cents: moved };
    const maxNet = Math.max(...gm.players.map((p) => p.netCents));
    if (maxNet > 0) for (const p of gm.players) if (p.netCents === maxNet) wins.set(p.key, (wins.get(p.key) ?? 0) + 1);
  }
  const nightWin = top(players, (p) => wins.get(p.key) ?? 0, 2);

  const stats: Stats = {
    season: all
      ? { id: "all", name: "All time" }
      : (() => {
          const s = seasons.find((x) => x.id === seasonId);
          return { id: seasonId, name: s?.name ?? seasonId, startsOn: s?.startsOn };
        })(),
    seasons: seasons.map((s) => ({ id: s.id, name: s.name })),
    currency,
    games,
    totals: {
      games: games.length,
      movedCents: players.reduce((s, p) => s + p.perGame.reduce<number>((t, v) => t + (v !== null && v > 0 ? v : 0), 0), 0),
      avgPlayers: games.length
        ? Math.round((games.reduce((s, g) => s + g.players.length, 0) / games.length) * 10) / 10
        : 0,
    },
    players,
    awards: {
      hotStreak: hot && { names: hot.names, keys: hot.keys, count: hot.value },
      biggestNight: night && { names: night.names, keys: night.keys, cents: night.value },
      coldStreak: cold && { names: cold.names, keys: cold.keys, count: cold.value },
      worstNight: ouch && { names: ouch.names, keys: ouch.keys, cents: -ouch.value },
      rollercoaster: coaster && { names: coaster.names, keys: coaster.keys, cents: coaster.value },
      comeback: comeback && { names: comeback.names, keys: comeback.keys, cents: comeback.value },
      atm: atm && { names: atm.names, keys: atm.keys, perNight: atm.value },
      rebuyKing: rebuy && { names: rebuy.names, keys: rebuy.keys, count: rebuy.value },
      wildestNight: wild,
      nightWinner: nightWin && { names: nightWin.names, keys: nightWin.keys, count: nightWin.value },
    },
  };

  if (all) {
    stats.bySeason = [];
    for (const s of [...seasons].reverse()) {
      const nets: Record<string, number> = {};
      let any = false;
      for (const g of ordered) {
        if (seasonOf(g, seasons) !== s.id) continue;
        any = true;
        for (const p of g.players) {
          if (isRemoved(p.name)) continue;
          const k = resolve(p.name);
          nets[k] = (nets[k] ?? 0) + p.netCents;
        }
      }
      if (any) stats.bySeason.push({ id: s.id, name: s.name, nets });
    }
  }
  return stats;
}

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

async function loadStats(env: Env, group: GroupRow, seasonParam: string | null): Promise<Stats | null> {
  const [gr, sr, ar, hr] = await env.DB.batch([
    env.DB.prepare("SELECT payload FROM games WHERE group_id = ? AND deleted_at IS NULL").bind(group.id),
    env.DB.prepare("SELECT id, name, starts_on FROM seasons WHERE group_id = ?").bind(group.id),
    env.DB.prepare("SELECT from_key, to_key FROM aliases WHERE group_id = ?").bind(group.id),
    env.DB.prepare("SELECT key, mode FROM hidden_players WHERE group_id = ?").bind(group.id),
  ]);
  const games = (gr!.results as { payload: string }[]).map((r) => JSON.parse(r.payload) as GamePayload);
  const manual = (sr!.results as { id: number; name: string; starts_on: string }[]).map(
    (r): ManualSeason => ({ id: r.id, name: r.name, startsOn: r.starts_on }),
  );
  const today = todayIn(group.tz);
  // Games dated after "today" (clock skew, odd device clocks) still get their own season.
  const latest = games.reduce((m, x) => (localDate(x) > m ? localDate(x) : m), today);
  const todayMarker = { createdAt: `${today}T12:00:00.000Z`, tzOffsetMinutes: 0 };
  const seasons = seasonsFor([...games, todayMarker], manual, latest);
  const id = seasonParam ?? currentSeason(seasons, today).id;
  if (id !== "all" && !seasons.some((s) => s.id === id)) return null;
  const stats = computeStats(
    games,
    id,
    seasons,
    ar!.results as unknown as AliasRow[],
    hr!.results as unknown as HiddenRow[],
    group.currency,
  );
  stats.group = { name: group.name, slug: group.slug, public: !!group.public, currency: group.currency };
  return stats;
}

/** Cached by (group, version, season). The default season is keyed by today's date so rollover refreshes. */
export async function getStats(env: Env, group: GroupRow, seasonParam: string | null): Promise<Stats | null> {
  // Only syntactically valid season ids may reach the cache, so keys cannot be forged (e.g. "cur:...").
  if (seasonParam !== null && !/^(all|\d{4}|m\d{1,10})$/.test(seasonParam)) return null;
  const keyPart = seasonParam ?? `cur:${todayIn(group.tz)}`;
  return cachedJson<Stats>(statsCacheKey(group.id, group.version, keyPart), () => loadStats(env, group, seasonParam));
}

export async function statsRoute(req: Request, env: Env, slug: string): Promise<Response> {
  const group = await env.DB.prepare("SELECT * FROM groups WHERE slug = ?").bind(slug).first<GroupRow>();
  if (!group) return json({ error: "not found" }, 404);
  const role = await roleFor(req, group);
  // A key that was sent must be valid even for a public group (the app joins with it);
  // browsers send no Authorization header and get the public rules.
  if (role === null && (!group.public || req.headers.has("Authorization"))) return json({ error: "unauthorized" }, 401);
  const season = new URL(req.url).searchParams.get("season");
  if (season === "all" && role !== "owner") return json({ error: "forbidden" }, 403);
  const stats = await getStats(env, group, season);
  if (!stats) return json({ error: "unknown season" }, 404);
  return json(role === null ? stats : { ...stats, role: role === "owner" ? "owner" : "member" });
}
