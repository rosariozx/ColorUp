import { SELF, env } from "cloudflare:test";
import { beforeEach, describe, expect, it } from "vitest";
import { resetRateLimit } from "../src/index";
import { todayIn } from "../src/seasons";
import { PALETTE, computeStats } from "../src/stats";
import { seasonsFor } from "../src/seasons";
import type { GamePayload } from "../src/types";
import { earlierSeasons, gameId, season2027 } from "./fixtures";

const ADMIN = { Authorization: "Bearer test-admin", "Content-Type": "application/json" };
const calc = (games: GamePayload[], season = "2027", aliases: any[] = [], hidden: any[] = []) =>
  computeStats(games, season, seasonsFor(games, [], "2027-04-01"), aliases, hidden, "dollar");
const by = (s: ReturnType<typeof calc>, name: string) => s.players.find((p) => p.name === name)!;

function g(id: number, day: number, rows: [string, number][]): GamePayload {
  return {
    schema: 1, id: gameId(id), code: "X", createdAt: new Date(Date.UTC(2027, 1, day, 12)).toISOString(),
    tzOffsetMinutes: 0, clientRevision: 1, config: { startingAmount: 50, chipsPerUnit: 100 },
    players: rows.map(([name, c]) => ({ name, buyInCount: 1, remainingChips: 5000 + c, netCents: c })),
  };
}

describe("computeStats fixture", () => {
  const s = calc(season2027());
  it("standings, order and totals", () => {
    expect(s.players.map((p) => [p.name, p.netCents])).toEqual([
      ["Alice", 12800], ["Sam", 9200], ["Priya", 200], ["Nina", -2300], ["Marcus", -9000], ["Leo", -10900],
    ]);
    expect(s.totals.games).toBe(12);
    expect(s.games[0]!.date).toBe("2027-01-03");
    expect(s.games).toHaveLength(12);
    expect(s.season.id).toBe("2027");
  });
  it("wins, best/worst, streaks, last5, buy-ins", () => {
    const a = by(s, "Alice");
    expect([a.games, a.wins, a.bestCents, a.worstCents, a.streak, a.buyIns]).toEqual([11, 8, 4000, -2000, "W2", 14]);
    expect(a.last5).toEqual([1500, 2200, -800, 1800, 1000]);
    expect(by(s, "Sam")).toMatchObject({ games: 12, wins: 8, streak: "W1", buyIns: 13 });
    expect(by(s, "Nina").streak).toBe("");
    expect(by(s, "Marcus").buyIns).toBe(24);
    expect(by(s, "Leo").buyIns).toBe(19);
    expect(by(s, "Priya").buyIns).toBe(15);
    expect(by(s, "Nina").buyIns).toBe(8);
  });
  it("perGame aligns, cumulative carries forward", () => {
    const a = by(s, "Alice");
    expect(a.perGame).toHaveLength(12);
    expect(a.perGame[4]).toBeNull();
    expect(a.cumulative[3]).toBe(6100);
    expect(a.cumulative[4]).toBe(6100);
    expect(a.cumulative[11]).toBe(12800);
    expect(by(s, "Nina").cumulative[0]).toBeNull();
    expect(by(s, "Nina").last5).toEqual([-500, -800, 1000, -1000, -600, 0].slice(-5));
  });
  it("awards", () => {
    expect(s.awards).toEqual({
      hotStreak: { names: ["Alice"], keys: ["alice"], count: 2 },
      biggestNight: { names: ["Alice"], keys: ["alice"], cents: 4000 },
      coldStreak: { names: ["Leo"], keys: ["leo"], count: 2 },
      worstNight: { names: ["Marcus"], keys: ["marcus"], cents: -3000 },
      rollercoaster: { names: ["Alice"], keys: ["alice"], cents: 6000 },
      comeback: { names: ["Priya"], keys: ["priya"], cents: 2600 },
      atm: { names: ["Marcus"], keys: ["marcus"], perNight: 2.2 },
      rebuyKing: { names: ["Marcus"], keys: ["marcus"], count: 24 },
      wildestNight: { date: "2027-01-03", cents: 5600 },
      nightWinner: { names: ["Alice", "Sam"], keys: ["alice", "sam"], count: 5 },
    });
  });
  it("movedCents is sum of positive nets", () => {
    const pos = season2027().flatMap((x) => x.players).reduce((t, p) => t + Math.max(0, p.netCents), 0);
    expect(s.totals.movedCents).toBe(pos);
  });
  it("colour is deterministic FNV-1a mod 8 into the palette", () => {
    // R11: colour slot = order of first appearance across all games, cycling the palette.
    expect(["Alice", "Sam", "Priya", "Marcus", "Leo", "Nina"].map((n) => by(s, n).color)).toEqual(PALETTE.slice(0, 6));
    expect(by(s, "Alice").color).toBe("#5B5BD6");
    // Colours are stable across seasons and all-time.
    const all = calc([...earlierSeasons(), ...season2027()], "all");
    const y25 = calc([...earlierSeasons(), ...season2027()], "2025");
    for (const n of ["Alice", "Sam", "Nina"]) {
      expect(by(all, n).color).toBe(by(s, n).color);
      expect(by(y25, n).color).toBe(by(s, n).color);
    }
  });
});

describe("computeStats rules", () => {
  it("ties list every name", () => {
    const s = calc([g(1, 1, [["A", 1000], ["B", 1000], ["C", -2000]]), g(2, 2, [["A", 500], ["B", 500], ["C", -1000]]), g(3, 3, [["A", 100], ["B", 100], ["C", -200]])]);
    expect(s.awards.hotStreak).toEqual({ names: ["A", "B"], keys: ["a", "b"], count: 3 });
    expect(s.awards.biggestNight).toEqual({ names: ["A", "B"], keys: ["a", "b"], cents: 1000 });
    expect(s.awards.worstNight).toEqual({ names: ["C"], keys: ["c"], cents: -2000 });
    expect(s.awards.coldStreak).toEqual({ names: ["C"], keys: ["c"], count: 3 });
  });
  it("a zero breaks a streak; streak awards need 2 in a row; no losses, no worst night", () => {
    const s = calc([g(1, 1, [["A", 100], ["B", -100]]), g(2, 2, [["A", 0], ["B", 0]]), g(3, 3, [["A", 100], ["B", -100]])]);
    expect(by(s, "A").streak).toBe("W1");
    expect(s.awards.hotStreak).toBeNull();
    const two = calc([g(1, 1, [["A", 100], ["B", -100]]), g(2, 2, [["A", 100], ["B", -100]])]);
    expect(two.awards.coldStreak).toEqual({ names: ["B"], keys: ["b"], count: 2 });
    expect(s.awards.coldStreak).toBeNull();
    const even = calc([g(1, 1, [["A", 0], ["B", 0]])]);
    expect(even.awards.worstNight).toBeNull();
    expect(by(two, "A").streak).toBe("W2");
    expect(by(two, "B").streak).toBe("L2");
  });
  it("the six wide-scoreboard facts follow their rules", () => {
    const games = [
      g(1, 1, [["A", 1000], ["B", 1000], ["C", -2000]]),
      g(2, 2, [["A", -500], ["B", 700], ["C", -200]]),
      g(3, 3, [["A", -300], ["B", -400], ["C", 700], ["D", 5000]]),
      g(4, 4, [["A", 200], ["B", 100], ["C", -300], ["D", -5000]]),
    ];
    for (const gm of games) for (const p of gm.players) if (p.name === "D") p.buyInCount = 9;
    const s = calc(games);
    expect(s.players.map((p) => p.name)).toEqual(["B", "A", "D", "C"]);
    // D has only 2 games: ignored by rollercoaster and atm, but still the rebuy king.
    expect(s.awards.rollercoaster).toEqual({ names: ["C"], keys: ["c"], cents: 2700 });
    expect(s.awards.atm).toEqual({ names: ["B", "A", "C"], keys: ["b", "a", "c"], perNight: 1 });
    expect(s.awards.rebuyKing).toEqual({ names: ["D"], keys: ["d"], count: 18 });
    // C sank to -2200 and ended at -1800.
    expect(s.awards.comeback).toEqual({ names: ["C"], keys: ["c"], cents: 400 });
    // Night 1 is a tie for top: both count. Night 2 B, night 3 D, night 4 A.
    expect(s.awards.nightWinner).toEqual({ names: ["B", "A"], keys: ["b", "a"], count: 2 });
    expect(s.awards.wildestNight).toEqual({ date: "2027-02-03", cents: 5700 });

    const never = calc([g(1, 1, [["A", 100], ["B", -100]]), g(2, 2, [["A", 100], ["B", -100]])]);
    expect(never.awards.comeback).toBeNull(); // nobody climbed from below zero
    const tie = calc([g(1, 1, [["A", 500], ["B", -500]]), g(2, 2, [["A", -500], ["B", 500]])]);
    expect(tie.awards.wildestNight).toEqual({ date: "2027-02-01", cents: 500 });
    const flat = calc([g(1, 1, [["A", 0], ["B", 0]]), g(2, 2, [["A", 0], ["B", 0]])]);
    expect(flat.awards.wildestNight).toBeNull();
    expect(flat.awards.nightWinner).toBeNull();
  });
  it("colours cycle after 8 players; a later season keeps earlier slots", () => {
    const names = ["P1", "P2", "P3", "P4", "P5", "P6", "P7", "P8", "P9"];
    const s = calc([g(1, 1, names.map((n) => [n, 0] as [string, number])), g(2, 2, [["P9", 100], ["P1", -100]])], "2027");
    expect(by(s, "P9").color).toBe(PALETTE[0]);
    expect(by(s, "P8").color).toBe(PALETTE[7]);
  });
  it("alias merges and unmerges", () => {
    const games = [g(1, 1, [["Bob", 100], ["X", -100]]), g(2, 2, [["Robert", 300], ["X", -300]])];
    const merged = calc(games, "2027", [{ from_key: "bob", to_key: "robert" }]);
    expect(merged.players.map((p) => [p.name, p.netCents, p.games])).toEqual([["Robert", 400, 2], ["X", -400, 2]]);
    const plain = calc(games);
    expect(plain.players).toHaveLength(3);
  });
  it("name is the newest spelling", () => {
    const s = calc([g(1, 1, [["alice", 100], ["B", -100]]), g(2, 2, [["ALICE", 100], ["B", -100]])]);
    expect(by(s, "ALICE").games).toBe(2);
  });
  it("removed excluded everywhere, anonymised shown as Player N", () => {
    const games = [g(1, 1, [["A", 100], ["B", -50], ["C", -50]]), g(2, 2, [["A", 100], ["D", -100]])];
    const s = calc(games, "2027", [], [{ key: "c", mode: "remove" }, { key: "b", mode: "anonymise" }, { key: "d", mode: "anonymise" }]);
    expect(s.players.map((p) => p.name).sort()).toEqual(["A", "Player 1", "Player 2"]);
    expect(JSON.stringify(s)).not.toMatch(/"[bcd]"|"anon:3"/i);
    expect(s.players.map((p) => p.key).sort()).toEqual(["a", "anon:1", "anon:2"]);
    // A=0, B(anon:1)=1, C removed takes no slot, D(anon:2)=2.
    expect(by(s, "A").color).toBe(PALETTE[0]);
    expect(by(s, "Player 1").color).toBe(PALETTE[1]);
    expect(by(s, "Player 2").color).toBe(PALETTE[2]);
    expect(s.games).toHaveLength(2);
    expect(s.games[0]!.players).toHaveLength(2);
    expect(s.totals.movedCents).toBe(200);
  });
  it("all-time has bySeason", () => {
    const games = [...earlierSeasons(), ...season2027()];
    const s = calc(games, "all");
    expect(s.season).toEqual({ id: "all", name: "All time" });
    expect(by(s, "Alice").netCents).toBe(42800);
    expect(s.bySeason!.map((x) => x.id)).toEqual(["2025", "2026", "2027"]);
    expect(s.bySeason![0]!.nets["alice"]).toBe(12000);
    expect(s.bySeason![2]!.nets["alice"]).toBe(12800);
    expect(s.games).toHaveLength(14);
  });
});

describe("GET /api/g/:slug/stats", () => {
  let keys: any;
  async function mk(slug: string, isPublic = 1) {
    const r = await SELF.fetch("https://h.test/api/admin/groups", {
      method: "POST", headers: ADMIN,
      body: JSON.stringify({ slug, name: "Friday", currency: "dollar", tz: "Asia/Shanghai" }),
    });
    const b = (await r.json()) as any;
    await env.DB.prepare("UPDATE groups SET public = ? WHERE slug = ?").bind(isPublic, slug).run();
    const row = await env.DB.prepare("SELECT id FROM groups WHERE slug = ?").bind(slug).first<any>();
    return { ...b, id: row.id as string };
  }
  async function seed(id: string, games: GamePayload[]) {
    for (const p of games)
      await env.DB.prepare(
        "INSERT INTO games (group_id, id, device_id, revision, client_revision, created_at, payload, updated_at) VALUES (?,?,?,?,?,?,?,?)",
      ).bind(id, p.id, "d", 1, 1, Date.parse(p.createdAt), JSON.stringify(p), 0).run();
  }
  const get = (slug: string, q = "", key?: string) =>
    SELF.fetch(`https://h.test/api/g/${slug}/stats${q}`, key ? { headers: { Authorization: `Bearer ${key}` } } : {});
  beforeEach(() => resetRateLimit());

  it("public group returns stats with group info", async () => {
    keys = await mk("pub-one");
    await seed(keys.id, season2027());
    const r = await get("pub-one", "?season=2027");
    expect(r.status).toBe(200);
    const b = (await r.json()) as any;
    expect(b.group).toEqual({ name: "Friday", slug: "pub-one", public: true, currency: "dollar" });
    expect(b.players[0].name).toBe("Alice");
    expect(b.currency).toBe("dollar");
  });
  it("default season is the current one even when empty", async () => {
    const k = await mk("def-one");
    await seed(k.id, season2027());
    const b = (await (await get("def-one")).json()) as any;
    expect(b.season.id).toBe(todayIn("Asia/Shanghai").slice(0, 4));
    expect(b.games).toEqual([]);
    expect(b.seasons.map((s: any) => s.id)).toContain("2027");
  });
  it("forged cur: season is 404 and cannot poison the default page", async () => {
    const k = await mk("forge-one");
    await seed(k.id, season2027());
    const d = todayIn("Asia/Shanghai");
    expect((await get("forge-one", `?season=cur:${d}`)).status).toBe(404);
    expect((await get("forge-one", "?season=2099")).status).toBe(404);
    expect((await get("forge-one")).status).toBe(200);
  });
  it("private requires a key; 404s; all is owner only", async () => {
    const k = await mk("priv-one", 0);
    await seed(k.id, [...earlierSeasons(), ...season2027()]);
    expect((await get("priv-one", "?season=2027")).status).toBe(401);
    expect((await get("priv-one", "?season=2027", k.groupKey)).status).toBe(200);
    expect((await get("priv-one", "?season=2027", k.ownerKey)).status).toBe(200);
    expect((await get("nope-nope", "?season=2027")).status).toBe(404);
    expect((await get("priv-one", "?season=1999", k.ownerKey)).status).toBe(404);
    expect((await get("priv-one", "?season=all", k.groupKey)).status).toBe(403);
    const all = await get("priv-one", "?season=all", k.ownerKey);
    expect(all.status).toBe(200);
    const b = (await all.json()) as any;
    expect(b.players.find((p: any) => p.name === "Alice").netCents).toBe(42800);
    expect(b.bySeason).toHaveLength(3);
  });
  it("a sent key must be valid even when public; role says which key it is", async () => {
    const k = await mk("pub-role");
    const anon = await get("pub-role", "");
    expect(anon.status).toBe(200);
    expect(((await anon.json()) as any).role).toBeUndefined();
    expect((await get("pub-role", "", "not-a-key")).status).toBe(401);
    const bad = await SELF.fetch("https://h.test/api/g/pub-role/stats", { headers: { Authorization: "Basic x" } });
    expect(bad.status).toBe(401);
    expect(((await (await get("pub-role", "", k.groupKey)).json()) as any).role).toBe("member");
    expect(((await (await get("pub-role", "", k.ownerKey)).json()) as any).role).toBe("owner");
  });
  it("all is 403 for member and anonymous even when public", async () => {
    const k = await mk("pub-all");
    expect((await get("pub-all", "?season=all")).status).toBe(403);
    expect((await get("pub-all", "?season=all", k.groupKey)).status).toBe(403);
    expect((await get("pub-all", "?season=all", k.ownerKey)).status).toBe(200);
  });
  it("cache serves until version changes; an upload invalidates it", async () => {
    const k = await mk("cache-one");
    await seed(k.id, season2027());
    const first = (await (await get("cache-one", "?season=2027")).json()) as any;
    expect(first.totals.games).toBe(12);
    // Direct DB change without a version bump: cached copy still served.
    await env.DB.prepare("UPDATE games SET deleted_at = 1 WHERE group_id = ? AND id = ?").bind(k.id, gameId(100)).run();
    expect(((await (await get("cache-one", "?season=2027")).json()) as any).totals.games).toBe(12);
    // A real upload bumps the version, so the cache key changes.
    const extra = g(500, 1, [["Alice", 100], ["Sam", -100]]);
    extra.createdAt = "2027-02-10T12:00:00.000Z";
    extra.id = "00000000-0000-4000-8000-000000000500";
    const put = await SELF.fetch(`https://h.test/api/g/cache-one/games/${extra.id}`, {
      method: "PUT",
      headers: { Authorization: `Bearer ${k.groupKey}`, "X-Device-Id": "dev", "Content-Type": "application/json" },
      body: JSON.stringify(extra),
    });
    expect(put.status).toBe(200);
    const after = (await (await get("cache-one", "?season=2027")).json()) as any;
    expect(after.totals.games).toBe(12); // 12 - deleted one + new one
    expect(after.games.some((x: any) => x.id === extra.id)).toBe(true);
    expect(after.games.some((x: any) => x.id === gameId(100))).toBe(false);
  });
});
