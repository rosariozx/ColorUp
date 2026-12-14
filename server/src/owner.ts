import { hashKey, newKey, roleFor, safeEqual, type KeyRole } from "./auth";
import { openJoinKey, sealJoinKey } from "./joinkey";
import { normName, playerKey } from "./names";
import { localDate, previewMove, seasonsFor, todayIn, type ManualSeason } from "./seasons";
import { playerColours, playerNames } from "./stats";
import type { Env, GamePayload, GroupRow } from "./types";

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

const MAX_BODY = 4096;

type Body = Record<string, unknown>;

async function readBody(req: Request): Promise<Body | Response> {
  const declared = Number(req.headers.get("Content-Length"));
  if (Number.isFinite(declared) && declared > MAX_BODY) return json({ error: "too large" }, 413);
  const text = await req.text();
  if (new TextEncoder().encode(text).length > MAX_BODY) return json({ error: "too large" }, 413);
  try {
    const b = JSON.parse(text);
    if (b && typeof b === "object" && !Array.isArray(b)) return b as Body;
  } catch {
    /* fall through */
  }
  return json({ error: "invalid json" }, 400);
}

function decode(s: string): string | null {
  try {
    return decodeURIComponent(s);
  } catch {
    return null;
  }
}

function validDate(s: unknown): s is string {
  if (typeof s !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(s)) return false;
  const d = new Date(`${s}T00:00:00Z`);
  return !Number.isNaN(d.getTime()) && d.toISOString().slice(0, 10) === s;
}

const bumpStmt = (env: Env, groupId: string) =>
  env.DB.prepare("UPDATE groups SET version = version + 1 WHERE id = ? AND changes() > 0").bind(groupId);

/** Run one write plus the guarded version bump; returns rows changed by the write. */
async function write(env: Env, groupId: string, stmt: D1PreparedStatement): Promise<number> {
  const [r] = await env.DB.batch([stmt, bumpStmt(env, groupId)]);
  return r!.meta.changes;
}

async function allAliases(env: Env, groupId: string): Promise<Map<string, string>> {
  const r = await env.DB.prepare("SELECT from_key, to_key FROM aliases WHERE group_id = ?").bind(groupId).all<any>();
  return new Map(r.results.map((a: any) => [a.from_key as string, a.to_key as string]));
}

async function liveGames(env: Env, groupId: string): Promise<GamePayload[]> {
  const r = await env.DB.prepare("SELECT payload FROM games WHERE group_id = ? AND deleted_at IS NULL")
    .bind(groupId)
    .all<{ payload: string }>();
  return r.results.map((x) => JSON.parse(x.payload) as GamePayload);
}

/** Owner only: every player (aliases applied), hidden ones with their `hidden` mode. */
async function listPlayers(env: Env, group: GroupRow): Promise<Response> {
  const [games, alias, hr] = await Promise.all([
    liveGames(env, group.id),
    allAliases(env, group.id),
    env.DB.prepare("SELECT key, mode FROM hidden_players WHERE group_id = ?").bind(group.id).all<any>(),
  ]);
  const modes = new Map<string, string>(hr.results.map((h: any) => [h.key as string, h.mode as string]));
  games.sort((a, b) => Date.parse(a.createdAt) - Date.parse(b.createdAt) || a.id.localeCompare(b.id));
  const colours = playerColours(
    games,
    [...alias].map(([from_key, to_key]) => ({ from_key, to_key })),
    hr.results.map((h: any) => ({ key: h.key as string, mode: h.mode as "remove" | "anonymise" })),
  );
  const out = new Map<string, { key: string; name: string; games: number; color?: string; hidden?: string }>();
  for (const g of games) {
    const seen = new Set<string>();
    for (const p of g.players) {
      const raw = playerKey(p.name);
      const k = alias.get(raw) ?? raw;
      const e = out.get(k) ?? { key: k, name: p.name, games: 0 };
      e.name = p.name; // newest spelling wins
      if (!seen.has(k)) {
        e.games++;
        seen.add(k);
      }
      out.set(k, e);
    }
  }
  for (const e of out.values()) {
    const c = colours.get(e.key);
    if (c) e.color = c;
    if (modes.has(e.key)) e.hidden = modes.get(e.key);
  }
  return json([...out.values()].sort((a, b) => b.games - a.games || a.name.localeCompare(b.name)));
}

/**
 * Member-visible player names for the add-player suggestions: every live player's newest
 * spelling (aliases applied), most games first. Hidden players (removed or anonymised) are
 * left out so a member never sees a name the owner hid.
 */
async function listNames(env: Env, group: GroupRow): Promise<Response> {
  const [games, alias, hr] = await Promise.all([
    liveGames(env, group.id),
    allAliases(env, group.id),
    env.DB.prepare("SELECT key FROM hidden_players WHERE group_id = ?").bind(group.id).all<any>(),
  ]);
  // A hidden row applies to the key it resolves to today (same rule as stats).
  const hidden = new Set<string>(hr.results.map((h: any) => alias.get(h.key as string) ?? (h.key as string)));
  games.sort((a, b) => Date.parse(a.createdAt) - Date.parse(b.createdAt) || a.id.localeCompare(b.id));
  const out = new Map<string, { name: string; games: number }>();
  for (const g of games) {
    const seen = new Set<string>();
    for (const p of g.players) {
      const raw = playerKey(p.name);
      const k = alias.get(raw) ?? raw;
      if (hidden.has(k)) continue;
      const e = out.get(k) ?? { name: p.name, games: 0 };
      e.name = p.name; // newest spelling wins
      if (!seen.has(k)) {
        e.games++;
        seen.add(k);
      }
      out.set(k, e);
    }
  }
  const names = [...out.values()].sort((a, b) => b.games - a.games || a.name.localeCompare(b.name));
  return json({ names: names.map((e) => e.name) });
}

async function addSeason(req: Request, env: Env, group: GroupRow): Promise<Response> {
  const b = await readBody(req);
  if (b instanceof Response) return b;
  const name = typeof b.name === "string" ? normName(b.name) : "";
  if ([...name].length < 1 || [...name].length > 40) return json({ error: "bad name" }, 400);
  if (!validDate(b.startsOn)) return json({ error: "bad startsOn" }, 400);
  const startsOn = b.startsOn;

  if (new URL(req.url).searchParams.get("preview") === "1") {
    const [games, sr] = await Promise.all([
      liveGames(env, group.id),
      env.DB.prepare("SELECT id, name, starts_on FROM seasons WHERE group_id = ?").bind(group.id).all<any>(),
    ]);
    const manual = sr.results.map((r: any): ManualSeason => ({ id: r.id, name: r.name, startsOn: r.starts_on }));
    const today = todayIn(group.tz);
    const latest = games.reduce((m, x) => (localDate(x) > m ? localDate(x) : m), today);
    const marker = { createdAt: `${today}T12:00:00.000Z`, tzOffsetMinutes: 0 };
    const seasons = seasonsFor([...games, marker], manual, latest);
    const moves = previewMove(games, startsOn, seasons).map((g) => ({
      id: g.id,
      date: localDate(g),
      players: g.players.map((p) => p.name),
    }));
    return json({ moves });
  }

  const [ins] = await env.DB.batch([
    env.DB.prepare("INSERT INTO seasons (group_id, name, starts_on) VALUES (?, ?, ?)").bind(group.id, name, startsOn),
    bumpStmt(env, group.id),
  ]);
  return json({ id: `m${ins!.meta.last_row_id}`, name, startsOn });
}

async function addAlias(req: Request, env: Env, group: GroupRow): Promise<Response> {
  const b = await readBody(req);
  if (b instanceof Response) return b;
  if (typeof b.from !== "string" || typeof b.to !== "string") return json({ error: "bad alias" }, 400);
  const from = playerKey(b.from);
  const to = playerKey(b.to);
  if (!from || !to || [...from].length > 80 || [...to].length > 80) return json({ error: "bad alias" }, 400);
  if (from === to) return json({ error: "same player" }, 400);
  const alias = await allAliases(env, group.id);
  let root = to;
  for (let i = 0; i < 1000 && alias.has(root); i++) root = alias.get(root)!;
  if (root === from) return json({ error: "cycle" }, 400);
  if (alias.get(from) === root && ![...alias.values()].includes(from)) return json({ from, to: root });
  await env.DB.batch([
    env.DB.prepare("UPDATE aliases SET to_key = ? WHERE group_id = ? AND to_key = ?").bind(root, group.id, from),
    env.DB.prepare("INSERT OR REPLACE INTO aliases (group_id, from_key, to_key) VALUES (?, ?, ?)").bind(
      group.id,
      from,
      root,
    ),
    bumpStmt(env, group.id),
  ]);
  return json({ from, to: root });
}

const joinUrl = (req: Request, g: GroupRow, key: string) => `${new URL(req.url).origin}/j/${g.slug}#${key}`;

export async function ownerRoute(req: Request, env: Env, parts: string[]): Promise<Response | null> {
  // parts: api g :slug ...rest
  const slug = parts[2]!;
  const rest = parts.slice(3);
  const m = req.method;
  const r0 = rest[0];
  const n = rest.length;

  type Handler = (role: KeyRole, group: GroupRow) => Promise<Response>;
  let h: Handler | null = null;
  /** Routes a member (group key) may call; everything else is owner only. */
  let memberOk = false;
  const id = n >= 2 ? decode(rest[1]!) : null;

  if (r0 === "names" && n === 1 && m === "GET") {
    memberOk = true;
    h = (_r, g) => listNames(env, g);
  } else if (r0 === "games" && n === 2 && m === "DELETE") {
    h = async (_r, g) => {
      const gid = (id ?? "").toLowerCase();
      const row = await env.DB.prepare("SELECT deleted_at FROM games WHERE group_id = ? AND id = ?").bind(g.id, gid).first<any>();
      if (!row) return json({ error: "not found" }, 404);
      await write(
        env,
        g.id,
        env.DB.prepare(
          "UPDATE games SET deleted_at = ?, updated_at = ?, revision = revision + 1 WHERE group_id = ? AND id = ? AND deleted_at IS NULL",
        ).bind(Date.now(), Date.now(), g.id, gid),
      );
      return json({ status: "deleted" });
    };
  } else if (r0 === "games" && n === 3 && m === "POST" && rest[2] === "restore") {
    h = async (_r, g) => {
      const gid = (id ?? "").toLowerCase();
      const row = await env.DB.prepare("SELECT 1 FROM games WHERE group_id = ? AND id = ?").bind(g.id, gid).first();
      if (!row) return json({ error: "not found" }, 404);
      await write(
        env,
        g.id,
        env.DB.prepare(
          "UPDATE games SET deleted_at = NULL, updated_at = ?, revision = revision + 1 WHERE group_id = ? AND id = ? AND deleted_at IS NOT NULL",
        ).bind(Date.now(), g.id, gid),
      );
      return json({ status: "restored" });
    };
  } else if (r0 === "games" && n === 3 && m === "POST" && rest[2] === "rebind") {
    h = async (_r, g) => {
      const b = await readBody(req);
      if (b instanceof Response) return b;
      if (typeof b.deviceId !== "string" || !b.deviceId || b.deviceId.length > 100)
        return json({ error: "bad deviceId" }, 400);
      const gid = (id ?? "").toLowerCase();
      const row = await env.DB.prepare("SELECT 1 FROM games WHERE group_id = ? AND id = ?").bind(g.id, gid).first();
      if (!row) return json({ error: "not found" }, 404);
      await write(
        env,
        g.id,
        env.DB.prepare("UPDATE games SET device_id = ?, updated_at = ? WHERE group_id = ? AND id = ? AND device_id != ?").bind(
          b.deviceId,
          Date.now(),
          g.id,
          gid,
          b.deviceId,
        ),
      );
      return json({ status: "rebound" });
    };
  } else if (r0 === "removed" && n === 1 && m === "GET") {
    h = async (_r, g) => {
      const [r, live, alias, hr] = await Promise.all([
        env.DB.prepare(
          "SELECT id, deleted_at, payload FROM games WHERE group_id = ? AND deleted_at IS NOT NULL ORDER BY deleted_at DESC",
        )
          .bind(g.id)
          .all<any>(),
        liveGames(env, g.id),
        allAliases(env, g.id),
        env.DB.prepare("SELECT key, mode FROM hidden_players WHERE group_id = ?").bind(g.id).all<any>(),
      ]);
      const removed = r.results.map((x: any) => ({ x, p: JSON.parse(x.payload) as GamePayload }));
      // Same names as the Games page: aliases merged, removed players left out, anonymised as Player N.
      const names = playerNames(
        live,
        [...alias].map(([from_key, to_key]) => ({ from_key, to_key })),
        hr.results.map((h: any) => ({ key: h.key as string, mode: h.mode as "remove" | "anonymise" })),
        removed.map((e) => e.p),
      );
      return json(
        removed.map(({ x, p }) => {
          const merged = new Map<string, { netCents: number; buyIns: number }>();
          for (const q of p.players) {
            if (names.isRemoved(q.name)) continue;
            const k = names.resolve(q.name);
            const m = merged.get(k) ?? { netCents: 0, buyIns: 0 };
            m.netCents += q.netCents;
            m.buyIns += q.buyInCount;
            merged.set(k, m);
          }
          return {
            id: x.id,
            createdAt: p.createdAt,
            date: localDate(p),
            deletedAt: x.deleted_at,
            players: [...merged].map(([key, m]) => ({ key, name: names.displayName(key), ...m })),
          };
        }),
      );
    };
  } else if (r0 === "seasons" && n === 1 && m === "POST") {
    h = (_r, g) => addSeason(req, env, g);
  } else if (r0 === "seasons" && n === 2 && m === "DELETE") {
    h = async (_r, g) => {
      const m2 = /^m?(\d{1,10})$/.exec(id ?? "");
      if (!m2) return json({ error: "not found" }, 404);
      const c = await write(env, g.id, env.DB.prepare("DELETE FROM seasons WHERE group_id = ? AND id = ?").bind(g.id, Number(m2[1])));
      return c ? json({ status: "deleted" }) : json({ error: "not found" }, 404);
    };
  } else if (r0 === "players" && n === 1 && m === "GET") {
    h = (_r, g) => listPlayers(env, g);
  } else if (r0 === "players" && n === 3 && rest[2] === "hide" && (m === "POST" || m === "DELETE")) {
    h = async (_r, g) => {
      const raw = id === null ? "" : playerKey(id);
      if (!raw) return json({ error: "bad key" }, 400);
      const alias = await allAliases(env, g.id);
      const key = alias.get(raw) ?? raw;
      const hr = await env.DB.prepare("SELECT key, mode FROM hidden_players WHERE group_id = ?").bind(g.id).all<any>();
      const rows = hr.results as { key: string; mode: string }[];
      const same = (k: string) => (alias.get(k) ?? k) === key;
      if (m === "DELETE") {
        const del = rows.filter((x) => same(x.key));
        if (del.length) {
          await env.DB.batch([
            ...del.map((x) => env.DB.prepare("DELETE FROM hidden_players WHERE group_id = ? AND key = ?").bind(g.id, x.key)),
            env.DB.prepare("UPDATE groups SET version = version + 1 WHERE id = ?").bind(g.id),
          ]);
        }
        return json({ status: "unhidden", key });
      }
      const b = await readBody(req);
      if (b instanceof Response) return b;
      if (b.mode !== "remove" && b.mode !== "anonymise") return json({ error: "bad mode" }, 400);
      // Store the resolved key plus every raw key aliasing to it, so removing an alias later keeps it hidden.
      const targets = new Set<string>([key]);
      for (const [f, t] of alias) if (t === key) targets.add(f);
      const cur = new Map(rows.map((x) => [x.key, x.mode]));
      const todo = [...targets].filter((t) => cur.get(t) !== b.mode);
      if (todo.length)
        await env.DB.batch([
          ...todo.map((t) =>
            env.DB.prepare(
              "INSERT INTO hidden_players (group_id, key, mode) VALUES (?, ?, ?) ON CONFLICT(group_id, key) DO UPDATE SET mode = excluded.mode",
            ).bind(g.id, t, b.mode as string),
          ),
          env.DB.prepare("UPDATE groups SET version = version + 1 WHERE id = ?").bind(g.id),
        ]);
      return json({ status: "hidden", key, mode: b.mode });
    };
  } else if (r0 === "aliases" && n === 1 && m === "GET") {
    h = async (_r, g) => json([...(await allAliases(env, g.id))].map(([from, to]) => ({ from, to })));
  } else if (r0 === "aliases" && n === 1 && m === "POST") {
    h = (_r, g) => addAlias(req, env, g);
  } else if (r0 === "aliases" && n === 2 && m === "DELETE") {
    h = async (_r, g) => {
      const from = id === null ? "" : playerKey(id);
      const alias = await allAliases(env, g.id);
      const to = alias.get(from);
      if (to === undefined) return json({ error: "not found" }, 404);
      // If the target is hidden, the detached name must stay hidden with the same mode.
      const hr = await env.DB.prepare("SELECT key, mode FROM hidden_players WHERE group_id = ?").bind(g.id).all<any>();
      const modes = (hr.results as { key: string; mode: string }[]).filter((x) => x.key === from || (alias.get(x.key) ?? x.key) === to).map((x) => x.mode);
      const mode = modes.includes("remove") ? "remove" : modes.length ? "anonymise" : null;
      const stmts = [env.DB.prepare("DELETE FROM aliases WHERE group_id = ? AND from_key = ?").bind(g.id, from)];
      if (mode)
        for (const key of [from, to])
          stmts.push(
            env.DB.prepare(
              "INSERT INTO hidden_players (group_id, key, mode) VALUES (?, ?, ?) ON CONFLICT(group_id, key) DO UPDATE SET mode = excluded.mode",
            ).bind(g.id, key, mode),
          );
      stmts.push(env.DB.prepare("UPDATE groups SET version = version + 1 WHERE id = ?").bind(g.id));
      await env.DB.batch(stmts);
      return json({ status: "deleted" });
    };
  } else if (r0 === "settings" && n === 1 && m === "PUT") {
    h = async (_r, g) => {
      const b = await readBody(req);
      if (b instanceof Response) return b;
      if (typeof b.public !== "boolean") return json({ error: "bad public" }, 400);
      const v = b.public ? 1 : 0;
      await write(env, g.id, env.DB.prepare("UPDATE groups SET public = ? WHERE id = ? AND public != ?").bind(v, g.id, v));
      return json({ public: b.public });
    };
  } else if (r0 === "group-key" && n === 1 && m === "POST") {
    h = async (_r, g) => {
      const groupKey = newKey();
      const sealed = env.OWNER_VIEW_SECRET ? await sealJoinKey(env.OWNER_VIEW_SECRET, g.id, groupKey) : null;
      await env.DB.prepare("UPDATE groups SET group_key_hash = ?, group_key_sealed = ?, version = version + 1 WHERE id = ?")
        .bind(await hashKey(groupKey), sealed, g.id)
        .run();
      return json({ groupKey, join: joinUrl(req, g, groupKey) });
    };
  } else if (r0 === "join-link" && n === 1 && m === "GET") {
    // The current join link, for the owner to share. 404 "not stored" when the server
    // only has the key's hash (groups made before join keys were stored).
    h = async (_r, g) => {
      if (!env.OWNER_VIEW_SECRET) return json({ error: "not configured" }, 503);
      const key = await openJoinKey(env.OWNER_VIEW_SECRET, g.id, g.group_key_sealed);
      if (!key) return json({ error: "not stored" }, 404);
      return json({ join: joinUrl(req, g, key) });
    };
  } else if (r0 === "join-link" && n === 1 && m === "PUT") {
    // Save the CURRENT join key once (no reset): accepted only if it matches the stored hash.
    h = async (_r, g) => {
      if (!env.OWNER_VIEW_SECRET) return json({ error: "not configured" }, 503);
      const b = await readBody(req);
      if (b instanceof Response) return b;
      const raw = typeof b.join === "string" ? b.join.trim() : "";
      const key = raw.includes("#") ? raw.slice(raw.lastIndexOf("#") + 1) : raw;
      if (!key || key.length > 200 || !safeEqual(await hashKey(key), g.group_key_hash))
        return json({ error: "not this group's join link" }, 400);
      await env.DB.prepare("UPDATE groups SET group_key_sealed = ? WHERE id = ?")
        .bind(await sealJoinKey(env.OWNER_VIEW_SECRET, g.id, key), g.id)
        .run();
      return json({ join: joinUrl(req, g, key) });
    };
  }
  if (!h) return null;

  const group = await env.DB.prepare("SELECT * FROM groups WHERE slug = ?").bind(slug).first<GroupRow>();
  if (!group) return json({ error: "not found" }, 404);
  const role = await roleFor(req, group);
  if (role === null) return json({ error: "unauthorized" }, 401);
  if (role !== "owner" && !memberOk) return json({ error: "forbidden" }, 403);
  return h(role, group);
}
