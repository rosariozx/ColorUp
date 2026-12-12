import { SELF, env } from "cloudflare:test";
import { beforeEach, describe, expect, it } from "vitest";
import { resetRateLimit } from "../src/index";

const GID = "123e4567-e89b-42d3-a456-426614174000";
const GID2 = "223e4567-e89b-42d3-a456-426614174000";
const ADMIN = { Authorization: "Bearer test-admin", "Content-Type": "application/json" };

function payload(over: Record<string, unknown> = {}, id = GID) {
  return {
    schema: 1,
    id,
    code: "ABCD",
    createdAt: "2026-12-13T10:00:00.000Z",
    tzOffsetMinutes: 0,
    clientRevision: 1,
    config: { startingAmount: 20, chipsPerUnit: 100 },
    players: [
      { name: "Ann", buyInCount: 1, remainingChips: 3000, netCents: 500 },
      { name: "Bob", buyInCount: 1, remainingChips: 1000, netCents: -500 },
    ],
    ...over,
  };
}

async function mkGroup(slug: string) {
  const r = await SELF.fetch("https://h.test/api/admin/groups", {
    method: "POST",
    headers: ADMIN,
    body: JSON.stringify({ slug, name: "Friday", currency: "dollar", tz: "America/New_York" }),
  });
  return { r, body: (await r.json()) as any };
}

function put(slug: string, id: string, key: string, body: unknown, device = "dev-1", raw?: string) {
  return SELF.fetch(`https://h.test/api/g/${slug}/games/${id}`, {
    method: "PUT",
    headers: { Authorization: `Bearer ${key}`, "X-Device-Id": device, "Content-Type": "application/json" },
    body: raw ?? JSON.stringify(body),
  });
}

beforeEach(() => resetRateLimit());

describe("admin", () => {
  it("401 without token, 200 with; links absolute", async () => {
    const no = await SELF.fetch("https://h.test/api/admin/groups", {
      method: "POST",
      body: JSON.stringify({ slug: "abc", name: "n", currency: "dollar", tz: "UTC" }),
    });
    expect(no.status).toBe(401);
    const { r, body } = await mkGroup("fri-night");
    expect(r.status).toBe(200);
    expect(body.groupKey).toMatch(/^[A-Za-z0-9_-]{43}$/);
    expect(body.ownerKey).toMatch(/^[A-Za-z0-9_-]{43}$/);
    expect(body.links.public).toBe("https://h.test/s/fri-night");
    expect(body.links.join).toBe(`https://h.test/j/fri-night#${body.groupKey}`);
    expect(body.links.owner).toBe(`https://h.test/o/fri-night#${body.ownerKey}`);
    const row = await env.DB.prepare("SELECT group_key_hash h FROM groups WHERE slug='fri-night'").first<any>();
    expect(row.h).toMatch(/^[0-9a-f]{64}$/);
    expect(row.h).not.toBe(body.groupKey);
  });
  it("409 on duplicate slug; 400 on bad slug/tz", async () => {
    await mkGroup("dup-slug");
    expect((await mkGroup("dup-slug")).r.status).toBe(409);
    expect((await mkGroup("Bad Slug")).r.status).toBe(400);
    const r = await SELF.fetch("https://h.test/api/admin/groups", {
      method: "POST", headers: ADMIN,
      body: JSON.stringify({ slug: "tz-bad", name: "n", currency: "dollar", tz: "Mars/Base" }),
    });
    expect(r.status).toBe(400);
  });
  it("owner-key rotation invalidates the old key", async () => {
    const { body } = await mkGroup("rot-test");
    const rot = await SELF.fetch("https://h.test/api/admin/groups/rot-test/owner-key", { method: "POST", headers: ADMIN });
    expect(rot.status).toBe(200);
    const nk = (await rot.json()) as any;
    expect(nk.ownerKey).not.toBe(body.ownerKey);
    expect((await put("rot-test", GID, body.ownerKey, payload())).status).toBe(401);
    expect((await put("rot-test", GID, nk.ownerKey, payload())).status).toBe(200);
    expect((await put("rot-test", GID2, body.groupKey, payload({}, GID2))).status).toBe(200);
    const nf = await SELF.fetch("https://h.test/api/admin/groups/nope-x/owner-key", { method: "POST", headers: ADMIN });
    expect(nf.status).toBe(404);
  });
});

describe("PUT game", () => {
  it("stored, unchanged, replaced, hostedElsewhere, deleted", async () => {
    const { body } = await mkGroup("put-flow");
    const k = body.groupKey;
    let r = await put("put-flow", GID, k, payload());
    expect(r.status).toBe(200);
    expect(await r.json()).toEqual({ status: "stored", revision: 1 });

    r = await put("put-flow", GID, k, payload());
    expect(await r.json()).toEqual({ status: "unchanged", revision: 1 });

    r = await put("put-flow", GID, k, payload({ clientRevision: 2, code: "ZZZZ" }));
    expect(await r.json()).toEqual({ status: "replaced", revision: 2 });

    r = await put("put-flow", GID, k, payload({ clientRevision: 1 }));
    expect(await r.json()).toEqual({ status: "unchanged", revision: 2 });

    r = await put("put-flow", GID, k, payload({ clientRevision: 9 }), "dev-2");
    expect(r.status).toBe(409);
    expect(await r.json()).toEqual({ status: "hostedElsewhere" });

    // owner key from another device is still 409
    r = await put("put-flow", GID, body.ownerKey, payload({ clientRevision: 9 }), "dev-2");
    expect(r.status).toBe(409);

    const g = await env.DB.prepare("SELECT * FROM games WHERE id=?").bind(GID).first<any>();
    expect(g.revision).toBe(2);
    expect(g.client_revision).toBe(2);
    expect(g.device_id).toBe("dev-1");
    expect(g.created_at).toBe(Date.parse("2026-12-13T10:00:00.000Z"));
    expect(JSON.parse(g.payload).code).toBe("ZZZZ");

    await env.DB.prepare("UPDATE games SET deleted_at=1 WHERE id=?").bind(GID).run();
    r = await put("put-flow", GID, k, payload({ clientRevision: 50 }));
    expect(r.status).toBe(200);
    expect(await r.json()).toEqual({ status: "deleted", revision: 2 });
  });

  it("bumps group version on each write only", async () => {
    const { body } = await mkGroup("ver-test");
    const v = async () => (await env.DB.prepare("SELECT version v FROM groups WHERE slug='ver-test'").first<any>()).v;
    expect(await v()).toBe(0);
    await put("ver-test", GID, body.groupKey, payload());
    expect(await v()).toBe(1);
    await put("ver-test", GID, body.groupKey, payload());
    expect(await v()).toBe(1);
    await put("ver-test", GID, body.groupKey, payload({ clientRevision: 2 }));
    expect(await v()).toBe(2);
  });

  it("drops extra fields in stored payload", async () => {
    const { body } = await mkGroup("extra-drop");
    await put("extra-drop", GID, body.groupKey, payload({ evil: "x" }));
    const g = await env.DB.prepare("SELECT payload p FROM games WHERE id=?").bind(GID).first<any>();
    expect(JSON.parse(g.p).evil).toBeUndefined();
  });

  it("401 / 404 / 400 / 413", async () => {
    const { body } = await mkGroup("err-test");
    expect((await put("err-test", GID, "wrong", payload())).status).toBe(401);
    const noAuth = await SELF.fetch(`https://h.test/api/g/err-test/games/${GID}`, { method: "PUT", body: "{}" });
    expect(noAuth.status).toBe(401);
    expect((await put("nope-slug", GID, body.groupKey, payload())).status).toBe(404);
    expect((await put("err-test", "not-a-uuid", body.groupKey, payload())).status).toBe(400);
    expect((await put("err-test", GID2, body.groupKey, payload())).status).toBe(400); // id mismatch
    expect((await put("err-test", GID, body.groupKey, null, "d", "{bad json")).status).toBe(400);
    expect((await put("err-test", GID, body.groupKey, payload({ players: [
      { name: "A", buyInCount: 1, remainingChips: 0, netCents: 100 },
    ] }))).status).toBe(400); // nets not zero
    const noDev = await SELF.fetch(`https://h.test/api/g/err-test/games/${GID}`, {
      method: "PUT", headers: { Authorization: `Bearer ${body.groupKey}` }, body: JSON.stringify(payload()),
    });
    expect(noDev.status).toBe(400);
    const big = JSON.stringify(payload({ pad: "x".repeat(33 * 1024) }));
    expect((await put("err-test", GID, body.groupKey, null, "d", big)).status).toBe(413);
  });

  it("concurrent PUTs keep the highest clientRevision, never 500", async () => {
    for (const order of [[3, 4], [4, 3]]) {
      const slug = `conc-${order[0]}${order[1]}`;
      const { body } = await mkGroup(slug);
      const k = body.groupKey;
      await put(slug, GID, k, payload({ clientRevision: 2 }));
      const rs = await Promise.all(order.map((n) => put(slug, GID, k, payload({ clientRevision: n }))));
      for (const r of rs) expect(r.status).toBe(200);
      const g = await env.DB.prepare("SELECT client_revision c FROM games WHERE group_id=(SELECT id FROM groups WHERE slug=?)").bind(slug).first<any>();
      expect(g.c).toBe(4);
    }
    const { body } = await mkGroup("conc-new");
    const rs = await Promise.all([1, 2].map(() => put("conc-new", GID, body.groupKey, payload())));
    for (const r of rs) expect(r.status).toBe(200);
    const v = await env.DB.prepare("SELECT version v FROM groups WHERE slug='conc-new'").first<any>();
    expect(v.v).toBe(1);
  });

  it("429 after 60 PUTs per minute", async () => {
    const { body } = await mkGroup("rate-lim");
    let last = 0;
    for (let i = 0; i < 61; i++) {
      last = (await put("rate-lim", GID, body.groupKey, payload())).status;
      if (i < 60) expect(last).toBe(200);
    }
    expect(last).toBe(429);
  });
});
