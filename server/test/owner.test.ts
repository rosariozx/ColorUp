import { SELF, env } from "cloudflare:test";
import { beforeEach, describe, expect, it } from "vitest";
import { resetRateLimit } from "../src/index";
import type { GamePayload } from "../src/types";
import { gameId } from "./fixtures";

const ADMIN = { Authorization: "Bearer test-admin", "Content-Type": "application/json" };
const auth = (k: string) => ({ Authorization: `Bearer ${k}`, "Content-Type": "application/json" });

async function mk(slug: string) {
  const r = await SELF.fetch("https://h.test/api/admin/groups", {
    method: "POST",
    headers: ADMIN,
    body: JSON.stringify({ slug, name: "Club", currency: "dollar", tz: "Asia/Taipei" }),
  });
  const b = (await r.json()) as any;
  const row = await env.DB.prepare("SELECT id FROM groups WHERE slug = ?").bind(slug).first<any>();
  return { ...b, id: row.id as string, slug };
}
function game(n: number, createdAt: string, rows: [string, number][]): GamePayload {
  return {
    schema: 1, id: gameId(n), code: "X", createdAt, tzOffsetMinutes: 480, clientRevision: 1,
    config: { startingAmount: 50, chipsPerUnit: 100 },
    players: rows.map(([name, c]) => ({ name, buyInCount: 1, remainingChips: 5000 + c, netCents: c })),
  };
}
async function upload(k: any, p: GamePayload, device = "dev-1") {
  return SELF.fetch(`https://h.test/api/g/${k.slug}/games/${p.id}`, {
    method: "PUT",
    headers: { ...auth(k.groupKey), "X-Device-Id": device },
    body: JSON.stringify(p),
  });
}
const call = (k: any, method: string, path: string, key: string | null, body?: unknown) =>
  SELF.fetch(`https://h.test/api/g/${k.slug}${path}`, {
    method,
    headers: key ? auth(key) : { "Content-Type": "application/json" },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
const stats = async (k: any, q = "?season=2027") => (await (await SELF.fetch(`https://h.test/api/g/${k.slug}/stats${q}`)).json()) as any;
const version = async (k: any) => (await env.DB.prepare("SELECT version v FROM groups WHERE id = ?").bind(k.id).first<any>()).v as number;

const G1 = () => game(1, "2027-01-03T12:00:00Z", [["Alice", 1000], ["Bob", -1000]]);
const G2 = () => game(2, "2027-01-10T12:00:00Z", [["Alice", 500], ["Bob", -500]]);

beforeEach(() => resetRateLimit());

describe("auth matrix", () => {
  it("401 without/bad key, 403 group key, 404 unknown slug", async () => {
    const k = await mk("ow-auth");
    const endpoints: [string, string, unknown?][] = [
      ["DELETE", `/games/${gameId(1)}`],
      ["POST", `/games/${gameId(1)}/restore`],
      ["GET", "/removed"],
      ["POST", `/games/${gameId(1)}/rebind`, { deviceId: "x" }],
      ["POST", "/seasons", { name: "S", startsOn: "2027-06-01" }],
      ["DELETE", "/seasons/m1"],
      ["POST", "/aliases", { from: "a", to: "b" }],
      ["DELETE", "/aliases/a"],
      ["POST", "/players/a/hide", { mode: "remove" }],
      ["DELETE", "/players/a/hide"],
      ["PUT", "/settings", { public: false }],
      ["POST", "/group-key"],
      ["GET", "/players"],
    ];
    for (const [m, p, b] of endpoints) {
      expect((await call(k, m, p, null, b)).status, `${m} ${p} none`).toBe(401);
      expect((await call(k, m, p, "bad", b)).status, `${m} ${p} bad`).toBe(401);
      expect((await call(k, m, p, k.groupKey, b)).status, `${m} ${p} group`).toBe(403);
    }
    const r = await SELF.fetch("https://h.test/api/g/nope-none/removed", { headers: auth(k.ownerKey) });
    expect(r.status).toBe(404);
  });
});

describe("games", () => {
  it("delete tombstones, hides from stats immediately; restore brings it back", async () => {
    const k = await mk("ow-del");
    await upload(k, G1());
    await upload(k, G2());
    expect((await stats(k)).totals.games).toBe(2);
    expect((await stats(k)).group.currency).toBe("dollar");
    const v0 = await version(k);
    expect((await call(k, "DELETE", `/games/${gameId(1)}`, k.ownerKey)).status).toBe(200);
    expect(await version(k)).toBe(v0 + 1);
    expect((await stats(k)).totals.games).toBe(1);
    const rem = (await (await call(k, "GET", "/removed", k.ownerKey)).json()) as any[];
    expect(rem.map((x) => x.id)).toEqual([gameId(1)]);
    expect(rem[0].date).toBe("2027-01-03");
    expect(rem[0].players).toEqual([
      { key: "alice", name: "Alice", netCents: 1000, buyIns: 1 },
      { key: "bob", name: "Bob", netCents: -1000, buyIns: 1 },
    ]);
    // device re-upload is told it is deleted
    expect(((await (await upload(k, { ...G1(), clientRevision: 2 })).json()) as any).status).toBe("deleted");
    // idempotent: no bump
    const v1 = await version(k);
    await call(k, "DELETE", `/games/${gameId(1)}`, k.ownerKey);
    expect(await version(k)).toBe(v1);
    expect((await call(k, "POST", `/games/${gameId(1)}/restore`, k.ownerKey)).status).toBe(200);
    expect((await stats(k)).totals.games).toBe(2);
    expect(((await (await call(k, "GET", "/removed", k.ownerKey)).json()) as any[]).length).toBe(0);
    expect((await call(k, "DELETE", `/games/${gameId(9)}`, k.ownerKey)).status).toBe(404);
    expect((await call(k, "POST", `/games/${gameId(9)}/restore`, k.ownerKey)).status).toBe(404);
  });

  it("rebind lets a new device replace the game", async () => {
    const k = await mk("ow-rebind");
    await upload(k, G1(), "dev-1");
    expect((await upload(k, { ...G1(), clientRevision: 2 }, "dev-2")).status).toBe(409);
    const v0 = await version(k);
    expect((await call(k, "POST", `/games/${gameId(1)}/rebind`, k.ownerKey, { deviceId: "dev-2" })).status).toBe(200);
    expect(await version(k)).toBe(v0 + 1);
    const r = await upload(k, { ...game(1, "2027-01-03T12:00:00Z", [["Zed", 700], ["Bob", -700]]), clientRevision: 2 }, "dev-2");
    expect(((await r.json()) as any).status).toBe("replaced");
    expect((await stats(k)).players.map((p: any) => p.name)).toEqual(["Zed", "Bob"]);
    expect((await call(k, "POST", `/games/${gameId(9)}/rebind`, k.ownerKey, { deviceId: "d" })).status).toBe(404);
    expect((await call(k, "POST", `/games/${gameId(1)}/rebind`, k.ownerKey, {})).status).toBe(400);
  });
});

describe("seasons", () => {
  it("preview does not write; add reflects in stats immediately; delete too", async () => {
    const k = await mk("ow-season");
    await upload(k, G1());
    await upload(k, G2());
    expect((await stats(k, "?season=2027")).totals.games).toBe(2);
    const v0 = await version(k);
    const pv = (await (await call(k, "POST", "/seasons?preview=1", k.ownerKey, { name: "Spring", startsOn: "2027-01-08" })).json()) as any;
    expect(pv.moves).toEqual([{ id: gameId(2), date: "2027-01-10", players: ["Alice", "Bob"] }]);
    expect(await version(k)).toBe(v0);
    expect((await env.DB.prepare("SELECT count(*) c FROM seasons").first<any>()).c).toBe(0);

    const r = await call(k, "POST", "/seasons", k.ownerKey, { name: "  Spring ", startsOn: "2027-01-08" });
    const s = (await r.json()) as any;
    expect(s).toMatchObject({ name: "Spring", startsOn: "2027-01-08" });
    expect(s.id).toMatch(/^m\d+$/);
    expect(await version(k)).toBe(v0 + 1);
    expect((await stats(k, "?season=2027")).totals.games).toBe(1);
    expect((await stats(k, `?season=${s.id}`)).totals.games).toBe(1);

    expect((await call(k, "DELETE", `/seasons/${s.id}`, k.ownerKey)).status).toBe(200);
    expect((await stats(k, "?season=2027")).totals.games).toBe(2);
    expect((await call(k, "DELETE", `/seasons/${s.id}`, k.ownerKey)).status).toBe(404);
  });

  it("validates name and date", async () => {
    const k = await mk("ow-season-bad");
    for (const b of [
      { name: "", startsOn: "2027-01-01" },
      { name: "x".repeat(41), startsOn: "2027-01-01" },
      { name: "ok", startsOn: "2027-02-30" },
      { name: "ok", startsOn: "27-1-1" },
      { name: "ok" },
    ])
      expect((await call(k, "POST", "/seasons", k.ownerKey, b)).status).toBe(400);
  });
});

describe("aliases", () => {
  it("GET lists merges for the owner only", async () => {
    const k = await mk("alget");
    await call(k, "POST", "/aliases", k.ownerKey, { from: "Al", to: "alice" });
    const r = await call(k, "GET", "/aliases", k.ownerKey);
    expect(r.status).toBe(200);
    expect(await r.json()).toEqual([{ from: "al", to: "alice" }]);
    expect((await call(k, "GET", "/aliases", k.groupKey)).status).toBe(403);
  });

  it("merges names in stats immediately; chain flattens; cycle rejected", async () => {
    const k = await mk("ow-alias");
    await upload(k, G1());
    await upload(k, game(2, "2027-01-10T12:00:00Z", [["Al", 500], ["Bob", -500]]));
    expect((await stats(k)).players.length).toBe(3);
    const v0 = await version(k);
    expect((await call(k, "POST", "/aliases", k.ownerKey, { from: "Al", to: "alice" })).status).toBe(200);
    expect(await version(k)).toBe(v0 + 1);
    const st = await stats(k);
    expect(st.players.map((p: any) => p.key).sort()).toEqual(["alice", "bob"]);
    expect(st.players.find((p: any) => p.key === "alice").games).toBe(2);

    // a -> b -> c stored as a->c, b->c
    await call(k, "POST", "/aliases", k.ownerKey, { from: "a", to: "b" });
    await call(k, "POST", "/aliases", k.ownerKey, { from: "b", to: "c" });
    const rows = (await env.DB.prepare("SELECT from_key f, to_key t FROM aliases WHERE group_id = ? AND from_key IN ('a','b') ORDER BY f").bind(k.id).all<any>()).results;
    expect(rows).toEqual([{ f: "a", t: "c" }, { f: "b", t: "c" }]);
    // to that already aliases is followed
    await call(k, "POST", "/aliases", k.ownerKey, { from: "z", to: "a" });
    expect((await env.DB.prepare("SELECT to_key t FROM aliases WHERE group_id = ? AND from_key = 'z'").bind(k.id).first<any>()).t).toBe("c");

    expect((await call(k, "POST", "/aliases", k.ownerKey, { from: "c", to: "a" })).status).toBe(400);
    expect((await call(k, "POST", "/aliases", k.ownerKey, { from: "c", to: "c" })).status).toBe(400);
    expect((await call(k, "POST", "/aliases", k.ownerKey, { from: "Q", to: " q " })).status).toBe(400);

    const v1 = await version(k);
    expect((await call(k, "DELETE", "/aliases/Al", k.ownerKey)).status).toBe(200);
    expect(await version(k)).toBe(v1 + 1);
    expect((await stats(k)).players.length).toBe(3);
    expect((await call(k, "DELETE", "/aliases/Al", k.ownerKey)).status).toBe(404);
  });
});

describe("hide", () => {
  it("remove / anonymise reflect immediately; follows aliases; unhide restores", async () => {
    const k = await mk("ow-hide");
    await upload(k, G1());
    await upload(k, game(2, "2027-01-10T12:00:00Z", [["Al", 500], ["Bob", -500]]));
    await call(k, "POST", "/aliases", k.ownerKey, { from: "al", to: "alice" });
    const v0 = await version(k);
    // hidden key is the alias-resolved one, even when addressed via the alias, URL-encoded
    const r = await call(k, "POST", `/players/${encodeURIComponent("Al")}/hide`, k.ownerKey, { mode: "remove" });
    expect(((await r.json()) as any).key).toBe("alice");
    expect(await version(k)).toBe(v0 + 1);
    expect((await stats(k)).players.map((p: any) => p.name)).toEqual(["Bob"]);
    expect((await env.DB.prepare("SELECT key FROM hidden_players WHERE group_id = ? ORDER BY key").bind(k.id).all<any>()).results.map((x: any) => x.key)).toEqual(["al", "alice"]);

    await call(k, "POST", "/players/alice/hide", k.ownerKey, { mode: "anonymise" });
    expect((await stats(k)).players.map((p: any) => p.name).sort()).toEqual(["Bob", "Player 1"]);
    // same mode again: no bump
    const v1 = await version(k);
    await call(k, "POST", "/players/alice/hide", k.ownerKey, { mode: "anonymise" });
    expect(await version(k)).toBe(v1);

    expect((await call(k, "DELETE", "/players/alice/hide", k.ownerKey)).status).toBe(200);
    expect((await stats(k)).players.map((p: any) => p.name).sort()).toEqual(["Al", "Bob"]);
    expect((await call(k, "POST", "/players/alice/hide", k.ownerKey, { mode: "nope" })).status).toBe(400);
  });

  it("GET /players lists hidden players with their mode for the owner only", async () => {
    const k = await mk("ow-hlist");
    await upload(k, G1());
    await call(k, "POST", "/players/alice/hide", k.ownerKey, { mode: "remove" });
    await call(k, "POST", "/players/bob/hide", k.ownerKey, { mode: "anonymise" });
    const own = (await (await call(k, "GET", "/players", k.ownerKey)).json()) as any[];
    expect(own.find((p) => p.key === "alice").hidden).toBe("remove");
    expect(own.find((p) => p.key === "bob").hidden).toBe("anonymise");
    expect((await call(k, "GET", "/players", k.groupKey)).status).toBe(403);
  });
});

describe("join link for the owner to share", () => {
  it("new groups store the join key; only the owner can read it", async () => {
    const k = await mk("ow-jl");
    const r = await call(k, "GET", "/join-link", k.ownerKey);
    expect(r.status).toBe(200);
    expect(((await r.json()) as any).join).toBe(`https://h.test/j/ow-jl#${k.groupKey}`);
    expect((await call(k, "GET", "/join-link", k.groupKey)).status).toBe(403);
    expect((await call(k, "GET", "/join-link", null)).status).toBe(401);
    // Never stored in the clear.
    const row = await env.DB.prepare("SELECT group_key_sealed s FROM groups WHERE id = ?").bind(k.id).first<any>();
    expect(row.s).toMatch(/^v1\./);
    expect(row.s).not.toContain(k.groupKey);
  });

  it("reset: the new key is what GET returns, and the old one stops working", async () => {
    const k = await mk("ow-jl2");
    const reset = (await (await call(k, "POST", "/group-key", k.ownerKey)).json()) as any;
    const got = (await (await call(k, "GET", "/join-link", k.ownerKey)).json()) as any;
    expect(got.join).toBe(reset.join);
    expect(got.join).not.toContain(k.groupKey);
  });

  it("an older group without a stored key: 404, then saving the current link once (no reset) works", async () => {
    const k = await mk("ow-jl3");
    await env.DB.prepare("UPDATE groups SET group_key_sealed = NULL WHERE id = ?").bind(k.id).run();
    expect((await call(k, "GET", "/join-link", k.ownerKey)).status).toBe(404);
    const v0 = await version(k);
    // Wrong link refused; members can't save.
    expect((await call(k, "PUT", "/join-link", k.ownerKey, { join: "https://h.test/j/ow-jl3#nope" })).status).toBe(400);
    expect((await call(k, "PUT", "/join-link", k.ownerKey, { join: k.ownerKey })).status).toBe(400);
    expect((await call(k, "PUT", "/join-link", k.groupKey, { join: k.groupKey })).status).toBe(403);
    const ok = await call(k, "PUT", "/join-link", k.ownerKey, { join: `https://h.test/j/ow-jl3#${k.groupKey}` });
    expect(ok.status).toBe(200);
    expect(((await (await call(k, "GET", "/join-link", k.ownerKey)).json()) as any).join).toBe(
      `https://h.test/j/ow-jl3#${k.groupKey}`,
    );
    // The key itself didn't change: members keep working, scoreboard cache untouched.
    expect(await version(k)).toBe(v0);
    expect((await upload(k, G1())).status).toBe(200);
  });

  it("a sealed key from another group never opens here", async () => {
    const a = await mk("ow-jl4a");
    const b = await mk("ow-jl4b");
    const sa = await env.DB.prepare("SELECT group_key_sealed s FROM groups WHERE id = ?").bind(a.id).first<any>();
    await env.DB.prepare("UPDATE groups SET group_key_sealed = ? WHERE id = ?").bind(sa.s, b.id).run();
    expect((await call(b, "GET", "/join-link", b.ownerKey)).status).toBe(404);
  });
});

describe("removed games use the Games page names", () => {
  it("aliases merged into the current spelling, removed players dropped, anonymised as Player N", async () => {
    const k = await mk("ow-remnames");
    await upload(k, game(1, "2027-01-03T12:00:00Z", [["Alice", 1000], ["Cy", -1000]]));
    await upload(k, game(2, "2027-01-10T12:00:00Z", [["Al", 700], ["Bob", -300], ["Cy", -100], ["Dee", -300]]));
    await call(k, "POST", "/aliases", k.ownerKey, { from: "al", to: "alice" });
    await call(k, "POST", "/players/bob/hide", k.ownerKey, { mode: "remove" });
    await call(k, "POST", "/players/cy/hide", k.ownerKey, { mode: "anonymise" });
    await call(k, "DELETE", `/games/${gameId(2)}`, k.ownerKey);
    const before = await stats(k);
    const rem = (await (await call(k, "GET", "/removed", k.ownerKey)).json()) as any[];
    expect(rem[0].players).toEqual([
      { key: "alice", name: "Alice", netCents: 700, buyIns: 1 },
      { key: "anon:1", name: "Player 1", netCents: -100, buyIns: 1 },
      { key: "dee", name: "Dee", netCents: -300, buyIns: 1 },
    ]);
    // Looking at removed games changes nothing the scoreboard shows.
    expect(await stats(k)).toEqual(before);
    // Restored, the same players show (its "Al" is now the newest spelling).
    await call(k, "POST", `/games/${gameId(2)}/restore`, k.ownerKey);
    const g = (await stats(k)).games.find((x: any) => x.id === gameId(2));
    expect(g.players.map((p: any) => p.name)).toEqual(["Al", "Player 1", "Dee"]);
  });
});

describe("names for add-player suggestions", () => {
  it("members and owners get live names, newest spelling, most games first; hidden left out", async () => {
    const k = await mk("ow-names");
    await upload(k, game(1, "2027-01-03T12:00:00Z", [["Alice", 1000], ["Bob", -400], ["Cy", -600]]));
    await upload(k, game(2, "2027-01-10T12:00:00Z", [["Dee", 500], ["Al", -500]]));
    await upload(k, game(3, "2027-01-17T12:00:00Z", [["Eve", 300], ["Dee", -300], ["Gil", 0]]));
    await call(k, "POST", "/aliases", k.ownerKey, { from: "al", to: "alice" });
    await call(k, "POST", "/players/bob/hide", k.ownerKey, { mode: "remove" });
    await call(k, "POST", "/players/cy/hide", k.ownerKey, { mode: "anonymise" });
    const r = await call(k, "GET", "/names", k.groupKey);
    expect(r.status).toBe(200);
    expect(((await r.json()) as any).names).toEqual(["Al", "Dee", "Eve", "Gil"]);
    expect((await call(k, "GET", "/names", k.ownerKey)).status).toBe(200);
    expect((await call(k, "GET", "/names", null)).status).toBe(401);
    expect((await call(k, "GET", "/names", "nope")).status).toBe(401);
  });

  it("removed games don't contribute names; a hide via an alias spelling applies", async () => {
    const k = await mk("ow-names2");
    await upload(k, G1());
    await upload(k, game(2, "2027-01-10T12:00:00Z", [["Zed", 500], ["Al", -500]]));
    await call(k, "POST", "/aliases", k.ownerKey, { from: "al", to: "alice" });
    await call(k, "POST", "/players/al/hide", k.ownerKey, { mode: "remove" });
    await call(k, "DELETE", `/games/${gameId(2)}`, k.ownerKey);
    expect(((await (await call(k, "GET", "/names", k.groupKey)).json()) as any).names).toEqual(["Bob"]);
  });

  it("other member-key routes stay owner only", async () => {
    const k = await mk("ow-names3");
    for (const [m, p] of [["GET", "/players"], ["GET", "/removed"], ["GET", "/aliases"]] as const)
      expect((await call(k, m, p, k.groupKey)).status).toBe(403);
  });
});

describe("player colours", () => {
  it("GET /players carries each player's scoreboard colour, distinct per player", async () => {
    const k = await mk("ow-colour");
    await upload(k, game(1, "2027-01-03T12:00:00Z", [["Alice", 1000], ["Bob", -400], ["Cy", -600]]));
    await upload(k, game(2, "2027-01-10T12:00:00Z", [["Dee", 500], ["Al", -500]]));
    await call(k, "POST", "/aliases", k.ownerKey, { from: "al", to: "alice" });
    await call(k, "POST", "/players/cy/hide", k.ownerKey, { mode: "anonymise" });
    await call(k, "POST", "/players/bob/hide", k.ownerKey, { mode: "remove" });
    const own = (await (await call(k, "GET", "/players", k.ownerKey)).json()) as any[];
    const col = (key: string) => own.find((p) => p.key === key)?.color;
    const s = await stats(k);
    const sc = (key: string) => s.players.find((p: any) => p.key === key)?.color;
    // Same colour as on the scoreboard (stats keys), including an anonymised player.
    expect(col("alice")).toBe(sc("alice"));
    expect(col("dee")).toBe(sc("dee"));
    expect(col("cy")).toBe(sc("anon:1"));
    expect(col("alice")).toBeDefined();
    expect(new Set([col("alice"), col("cy"), col("dee")]).size).toBe(3);
    // Removed players take no colour slot.
    expect(col("bob")).toBeUndefined();
  });
});

describe("hide vs alias changes never leak a hidden name", () => {
  const leaks = async (k: any, name: string) => {
    const j = JSON.stringify(await stats(k));
    const h = await (await SELF.fetch(`https://h.test/s/${k.slug}?season=2027&lang=en`)).text();
    return j.includes(name) || h.includes(name);
  };
  it("alias added after anonymise", async () => {
    const k = await mk("ow-leak1");
    await upload(k, game(1, "2027-01-03T12:00:00Z", [["Zorgon", 1000], ["Bob", -1000]]));
    await call(k, "POST", "/players/zorgon/hide", k.ownerKey, { mode: "anonymise" });
    expect(await leaks(k, "Zorgon")).toBe(false);
    await call(k, "POST", "/aliases", k.ownerKey, { from: "zorgon", to: "zed" });
    expect(await leaks(k, "Zorgon")).toBe(false);
    await call(k, "POST", "/aliases", k.ownerKey, { from: "zed", to: "zack" });
    expect(await leaks(k, "Zorgon")).toBe(false);
  });
  it("alias removed after hide", async () => {
    const k = await mk("ow-leak2");
    await upload(k, game(1, "2027-01-03T12:00:00Z", [["Zorgon", 1000], ["Bob", -1000]]));
    await call(k, "POST", "/aliases", k.ownerKey, { from: "zorgon", to: "zed" });
    await call(k, "POST", "/players/zed/hide", k.ownerKey, { mode: "anonymise" });
    await call(k, "DELETE", "/aliases/zorgon", k.ownerKey);
    expect(await leaks(k, "Zorgon")).toBe(false);
    // alias added after the hide, then removed
    const k2 = await mk("ow-leak3");
    await upload(k2, game(1, "2027-01-03T12:00:00Z", [["Zorgon", 1000], ["Bob", -1000]]));
    await call(k2, "POST", "/players/zed/hide", k2.ownerKey, { mode: "remove" });
    await call(k2, "POST", "/aliases", k2.ownerKey, { from: "zorgon", to: "zed" });
    expect(await leaks(k2, "Zorgon")).toBe(false);
    await call(k2, "DELETE", "/aliases/zorgon", k2.ownerKey);
    expect(await leaks(k2, "Zorgon")).toBe(false);
  });
  it("alias delete: hidden rows that resolve to the target apply to the detached name", async () => {
    const k = await mk("ow-leak5");
    await upload(k, game(1, "2027-01-03T12:00:00Z", [["Zorgon", 1000], ["Zorgy", -1000]]));
    await call(k, "POST", "/players/zorgon/hide", k.ownerKey, { mode: "anonymise" });
    await call(k, "POST", "/aliases", k.ownerKey, { from: "zorgon", to: "zed" });
    await call(k, "POST", "/aliases", k.ownerKey, { from: "zorgy", to: "zed" });
    await call(k, "DELETE", "/aliases/zorgy", k.ownerKey);
    expect(await leaks(k, "Zorgy")).toBe(false);
    expect(await leaks(k, "Zorgon")).toBe(false);
    const k2 = await mk("ow-leak6");
    await upload(k2, game(1, "2027-01-03T12:00:00Z", [["Zorgon", 1000], ["Zorgy", -1000]]));
    await call(k2, "POST", "/players/zorgon/hide", k2.ownerKey, { mode: "remove" });
    await call(k2, "POST", "/aliases", k2.ownerKey, { from: "zorgon", to: "zed" });
    await call(k2, "POST", "/aliases", k2.ownerKey, { from: "zed", to: "zack" });
    await call(k2, "POST", "/aliases", k2.ownerKey, { from: "zorgy", to: "zack" });
    await call(k2, "DELETE", "/aliases/zorgy", k2.ownerKey);
    expect(await leaks(k2, "Zorgy")).toBe(false);
    expect(await leaks(k2, "Zorgon")).toBe(false);
  });
  it("alias delete: detaching the name that carries the hidden row keeps the rest hidden", async () => {
    const k = await mk("ow-leak8");
    await upload(k, game(1, "2027-01-03T12:00:00Z", [["Zorgon", 1000], ["Zorgy", -1000]]));
    await call(k, "POST", "/players/zorgon/hide", k.ownerKey, { mode: "anonymise" });
    await call(k, "POST", "/aliases", k.ownerKey, { from: "zorgon", to: "zed" });
    await call(k, "POST", "/aliases", k.ownerKey, { from: "zorgy", to: "zed" });
    await call(k, "DELETE", "/aliases/zorgon", k.ownerKey);
    expect(await leaks(k, "Zorgy")).toBe(false);
    expect(await leaks(k, "Zorgon")).toBe(false);
  });
  it("alias delete: strictest mode wins for the detached name", async () => {
    const k = await mk("ow-leak7");
    await upload(k, game(1, "2027-01-03T12:00:00Z", [["Zorgon", 1000], ["Zorgy", -1000]]));
    await call(k, "POST", "/aliases", k.ownerKey, { from: "zorgy", to: "zed" });
    await call(k, "POST", "/players/zed/hide", k.ownerKey, { mode: "anonymise" });
    await env.DB.prepare("INSERT INTO hidden_players (group_id, key, mode) VALUES (?, 'zorgon', 'remove')").bind(k.id).run();
    await call(k, "POST", "/aliases", k.ownerKey, { from: "zorgon", to: "zed" });
    await call(k, "DELETE", "/aliases/zorgy", k.ownerKey);
    const row = await env.DB.prepare("SELECT mode FROM hidden_players WHERE group_id = ? AND key = 'zorgy'").bind(k.id).first<any>();
    expect(row.mode).toBe("remove");
    expect(await leaks(k, "Zorgy")).toBe(false);
  });
  it("identical alias re-post does not bump; hide DELETE bumps; remove beats anonymise", async () => {
    const k = await mk("ow-leak4");
    await call(k, "POST", "/aliases", k.ownerKey, { from: "a", to: "b" });
    const v = await version(k);
    await call(k, "POST", "/aliases", k.ownerKey, { from: "a", to: "b" });
    expect(await version(k)).toBe(v);
    await call(k, "POST", "/players/b/hide", k.ownerKey, { mode: "anonymise" });
    const v1 = await version(k);
    expect((await call(k, "DELETE", "/players/a/hide", k.ownerKey)).status).toBe(200);
    expect(await version(k)).toBe(v1 + 1);
    expect(((await env.DB.prepare("SELECT count(*) c FROM hidden_players").first<any>()) as any).c).toBe(0);
  });
});

describe("misc bumps and validation", () => {
  it("restore, season delete and group-key reset bump the version", async () => {
    const k = await mk("ow-bumps");
    await upload(k, G1());
    await call(k, "DELETE", `/games/${gameId(1)}`, k.ownerKey);
    let v = await version(k);
    await call(k, "POST", `/games/${gameId(1)}/restore`, k.ownerKey);
    expect(await version(k)).toBe(v + 1);
    const s = (await (await call(k, "POST", "/seasons", k.ownerKey, { name: "S", startsOn: "2027-01-02" })).json()) as any;
    v = await version(k);
    await call(k, "DELETE", `/seasons/${s.id}`, k.ownerKey);
    expect(await version(k)).toBe(v + 1);
    v = await version(k);
    const before = await stats(k);
    await call(k, "POST", "/group-key", k.ownerKey);
    expect(await version(k)).toBe(v + 1);
    expect(await stats(k)).toEqual(before);
  });
  it("whitespace-only season name and char-count limits", async () => {
    const k = await mk("ow-names");
    expect((await call(k, "POST", "/seasons", k.ownerKey, { name: "   ", startsOn: "2027-01-01" })).status).toBe(400);
    expect((await call(k, "POST", "/seasons", k.ownerKey, { name: "😀".repeat(40), startsOn: "2027-01-01" })).status).toBe(200);
    expect((await call(k, "POST", "/seasons", k.ownerKey, { name: "😀".repeat(41), startsOn: "2027-01-01" })).status).toBe(400);
  });
});

describe("players list", () => {
  it("owner only: aliases applied, hidden players listed with their mode", async () => {
    const k = await mk("ow-players");
    await upload(k, G1());
    await upload(k, game(2, "2027-01-10T12:00:00Z", [["Al", 500], ["Bob", -500], ["Cy", 0]]));
    await call(k, "POST", "/aliases", k.ownerKey, { from: "al", to: "alice" });
    await call(k, "POST", "/players/cy/hide", k.ownerKey, { mode: "remove" });
    await call(k, "POST", "/players/bob/hide", k.ownerKey, { mode: "anonymise" });
    // Members must not see hidden players' real names.
    expect((await call(k, "GET", "/players", k.groupKey)).status).toBe(403);
    const list = (await (await call(k, "GET", "/players", k.ownerKey)).json()) as any[];
    expect(list).toEqual([
      { key: "alice", name: "Al", games: 2, color: "#5B5BD6" },
      { key: "bob", name: "Bob", games: 2, color: "#0E9F9B", hidden: "anonymise" },
      { key: "cy", name: "Cy", games: 1, hidden: "remove" },
    ]);
  });
});

describe("settings and group key", () => {
  it("public off needs a key, /s/ 404, and takes effect immediately", async () => {
    const k = await mk("ow-pub");
    await upload(k, G1());
    expect((await SELF.fetch("https://h.test/s/ow-pub")).status).toBe(200);
    const v0 = await version(k);
    expect((await call(k, "PUT", "/settings", k.ownerKey, { public: false })).status).toBe(200);
    expect(await version(k)).toBe(v0 + 1);
    expect((await SELF.fetch("https://h.test/api/g/ow-pub/stats")).status).toBe(401);
    expect((await call(k, "GET", "/stats", k.groupKey)).status).toBe(200);
    expect((await SELF.fetch("https://h.test/s/ow-pub")).status).toBe(404);
    expect((await call(k, "PUT", "/settings", k.ownerKey, { public: "no" })).status).toBe(400);
    await call(k, "PUT", "/settings", k.ownerKey, { public: true });
    expect((await SELF.fetch("https://h.test/s/ow-pub")).status).toBe(200);
  });

  it("group-key reset: old key 401, new key works, join URL", async () => {
    const k = await mk("ow-gk");
    const r = await call(k, "POST", "/group-key", k.ownerKey);
    const b = (await r.json()) as any;
    expect(b.join).toBe(`https://h.test/j/ow-gk#${b.groupKey}`);
    expect(b.groupKey).not.toBe(k.groupKey);
    expect((await call(k, "GET", "/stats", k.groupKey)).status).toBe(401);
    expect((await call(k, "GET", "/stats", b.groupKey)).status).toBe(200);
    expect((await call(k, "GET", "/removed", k.ownerKey)).status).toBe(200);
  });

  it("rejects oversized bodies", async () => {
    const k = await mk("ow-big");
    const r = await call(k, "POST", "/aliases", k.ownerKey, { from: "a", to: "x".repeat(5000) });
    expect(r.status).toBe(413);
  });
});
