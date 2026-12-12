import { roleFor } from "./auth";
import type { Env, GamePayload, GroupRow } from "./types";
import { MAX_BODY_BYTES, isUuid, validatePayload } from "./validate";

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

const WINDOW_MS = 60_000;
const LIMIT = 60;
const hits = new Map<string, number[]>();

export function resetRateLimit(): void {
  hits.clear();
}

function rateLimited(ip: string, now: number): boolean {
  if (hits.size > 100) {
    for (const [k, v] of hits) if (v.every((t) => now - t >= WINDOW_MS)) hits.delete(k);
  }
  const recent = (hits.get(ip) ?? []).filter((t) => now - t < WINDOW_MS);
  if (recent.length >= LIMIT) {
    hits.set(ip, recent);
    return true;
  }

  recent.push(now);
  hits.set(ip, recent);
  return false;
}

export async function putGame(req: Request, env: Env, slug: string, gameId: string): Promise<Response> {
  const ip = req.headers.get("CF-Connecting-IP") ?? "local";
  if (rateLimited(ip, Date.now())) return json({ error: "rate limited" }, 429);

  const group = await env.DB.prepare("SELECT * FROM groups WHERE slug = ?").bind(slug).first<GroupRow>();
  if (!group) return json({ error: "not found" }, 404);
  if ((await roleFor(req, group)) === null) return json({ error: "unauthorized" }, 401);

  gameId = gameId.toLowerCase();
  const deviceId = req.headers.get("X-Device-Id");
  if (!deviceId || deviceId.length > 100) return json({ error: "X-Device-Id required" }, 400);
  if (!isUuid(gameId)) return json({ error: "bad game id" }, 400);

  const declared = Number(req.headers.get("Content-Length"));
  if (Number.isFinite(declared) && declared > MAX_BODY_BYTES) return json({ error: "too large" }, 413);
  const text = await req.text();
  if (new TextEncoder().encode(text).length > MAX_BODY_BYTES) return json({ error: "too large" }, 413);
  let raw: unknown;
  try {
    raw = JSON.parse(text);
  } catch {
    return json({ error: "invalid json" }, 400);
  }
  const v = validatePayload(raw);
  if (!v.ok) return json({ error: v.error }, 400);
  const p: GamePayload = v.value;
  p.id = p.id.toLowerCase();
  if (p.id !== gameId) return json({ error: "id mismatch" }, 400);

  const now = Date.now();
  const bump = env.DB.prepare("UPDATE groups SET version = version + 1 WHERE id = ? AND changes() > 0").bind(group.id);
  const body = JSON.stringify(p);

  const read = () =>
    env.DB.prepare(
      "SELECT device_id, revision, client_revision, deleted_at FROM games WHERE group_id = ? AND id = ?",
    )
      .bind(group.id, gameId)
      .first<{ device_id: string; revision: number; client_revision: number; deleted_at: number | null }>();

  const existing = await read();
  if (!existing) {
    const [ins] = await env.DB.batch([
      env.DB.prepare(
        `INSERT INTO games (group_id, id, device_id, revision, client_revision, created_at, payload, deleted_at, updated_at)
         VALUES (?, ?, ?, 1, ?, ?, ?, NULL, ?) ON CONFLICT(group_id, id) DO NOTHING`,
      ).bind(group.id, gameId, deviceId, p.clientRevision, Date.parse(p.createdAt), body, now),
      bump,
    ]);
    if (ins!.meta.changes > 0) return json({ status: "stored", revision: 1 });
  } else if (existing.deleted_at === null && existing.device_id === deviceId) {
    const [upd] = await env.DB.batch([
      env.DB.prepare(
        `UPDATE games SET revision = revision + 1, client_revision = ?, payload = ?, updated_at = ?
         WHERE group_id = ? AND id = ? AND device_id = ? AND deleted_at IS NULL AND client_revision < ?`,
      ).bind(p.clientRevision, body, now, group.id, gameId, deviceId, p.clientRevision),
      bump,
    ]);
    if (upd!.meta.changes > 0) {
      const row = await read();
      return json({ status: "replaced", revision: row!.revision });
    }
  }

  // Nothing changed: re-read the current state and report it.
  const cur = await read();
  if (!cur) return json({ error: "conflict" }, 409);
  if (cur.deleted_at !== null) return json({ status: "deleted", revision: cur.revision });
  if (cur.device_id !== deviceId) return json({ status: "hostedElsewhere" }, 409);
  return json({ status: "unchanged", revision: cur.revision });
}
