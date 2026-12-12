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

  const deviceId = req.headers.get("X-Device-Id");
  if (!deviceId || deviceId.length > 100) return json({ error: "X-Device-Id required" }, 400);
  if (!isUuid(gameId)) return json({ error: "bad game id" }, 400);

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
  if (p.id.toLowerCase() !== gameId.toLowerCase()) return json({ error: "id mismatch" }, 400);

  const now = Date.now();
  const existing = await env.DB.prepare(
    "SELECT device_id, revision, client_revision, deleted_at FROM games WHERE group_id = ? AND id = ?",
  )
    .bind(group.id, gameId)
    .first<{ device_id: string; revision: number; client_revision: number; deleted_at: number | null }>();

  if (!existing) {
    await env.DB.batch([
      env.DB.prepare(
        `INSERT INTO games (group_id, id, device_id, revision, client_revision, created_at, payload, deleted_at, updated_at)
         VALUES (?, ?, ?, 1, ?, ?, ?, NULL, ?)`,
      ).bind(group.id, gameId, deviceId, p.clientRevision, Date.parse(p.createdAt), JSON.stringify(p), now),
      env.DB.prepare("UPDATE groups SET version = version + 1 WHERE id = ?").bind(group.id),
    ]);
    return json({ status: "stored", revision: 1 });
  }
  if (existing.deleted_at !== null) return json({ status: "deleted", revision: existing.revision });
  if (existing.device_id !== deviceId) return json({ status: "hostedElsewhere" }, 409);
  if (p.clientRevision <= existing.client_revision) return json({ status: "unchanged", revision: existing.revision });

  const revision = existing.revision + 1;
  await env.DB.batch([
    env.DB.prepare(
      "UPDATE games SET revision = ?, client_revision = ?, payload = ?, updated_at = ? WHERE group_id = ? AND id = ?",
    ).bind(revision, p.clientRevision, JSON.stringify(p), now, group.id, gameId),
    env.DB.prepare("UPDATE groups SET version = version + 1 WHERE id = ?").bind(group.id),
  ]);
  return json({ status: "replaced", revision });
}
