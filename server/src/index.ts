import { RACE_JS } from "./race_js";
import { hashKey, isAdmin, newKey } from "./auth";
import { ownerRoute } from "./owner";
import { putGame } from "./games";
import { allTimeRoute, appLinkPage, ownerViewRoute, publicPage } from "./page";
import { statsRoute } from "./stats";
import type { Env } from "./types";
import { sealJoinKey } from "./joinkey";

export { resetRateLimit } from "./games";

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

const SLUG = /^[a-z0-9][a-z0-9-]{2,39}$/;

function validTz(tz: unknown): boolean {
  if (typeof tz !== "string" || tz.length === 0) return false;
  try {
    new Intl.DateTimeFormat(undefined, { timeZone: tz });
    return true;
  } catch {
    return false;
  }
}

async function createGroup(req: Request, env: Env): Promise<Response> {
  let b: any;
  try {
    b = await req.json();
  } catch {
    return json({ error: "invalid json" }, 400);
  }
  const { slug, name, currency, tz } = b ?? {};
  if (typeof slug !== "string" || !SLUG.test(slug)) return json({ error: "bad slug" }, 400);
  if (typeof name !== "string" || name.trim().length < 1 || name.length > 80) return json({ error: "bad name" }, 400);
  if (typeof currency !== "string" || currency.length < 1 || currency.length > 20)
    return json({ error: "bad currency" }, 400);
  if (!validTz(tz)) return json({ error: "bad tz" }, 400);
  if (await env.DB.prepare("SELECT 1 FROM groups WHERE slug = ?").bind(slug).first())
    return json({ error: "slug exists" }, 409);

  const groupKey = newKey();
  const ownerKey = newKey();
  const id = crypto.randomUUID();
  try {
    await env.DB.prepare(
      `INSERT INTO groups (id, slug, name, currency, tz, group_key_hash, owner_key_hash, group_key_sealed, created_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    )
      .bind(
        id,
        slug,
        name.trim(),
        currency,
        tz,
        await hashKey(groupKey),
        await hashKey(ownerKey),
        env.OWNER_VIEW_SECRET ? await sealJoinKey(env.OWNER_VIEW_SECRET, id, groupKey) : null,
        Date.now(),
      )
      .run();
  } catch {
    return json({ error: "slug exists" }, 409); // lost a race on UNIQUE(slug)
  }
  const origin = new URL(req.url).origin;
  return json({
    groupKey,
    ownerKey,
    links: {
      public: `${origin}/s/${slug}`,
      join: `${origin}/j/${slug}#${groupKey}`,
      owner: `${origin}/o/${slug}#${ownerKey}`,
    },
  });
}

async function rotateOwnerKey(env: Env, slug: string): Promise<Response> {
  const ownerKey = newKey();
  const r = await env.DB.prepare("UPDATE groups SET owner_key_hash = ? WHERE slug = ?")
    .bind(await hashKey(ownerKey), slug)
    .run();
  if (!r.meta.changes) return json({ error: "not found" }, 404);
  return json({ ownerKey });
}

export default {
  async fetch(req: Request, env: Env): Promise<Response> {
    const url = new URL(req.url);
    const parts = url.pathname.split("/").filter(Boolean);
    const isGet = req.method === "GET" || req.method === "HEAD";

    if (parts[0] === "api" && parts[1] === "admin" && parts[2] === "groups") {
      if (!(await isAdmin(req, env.ADMIN_TOKEN))) return json({ error: "unauthorized" }, 401);
      if (req.method === "POST" && parts.length === 3) return createGroup(req, env);
      if (req.method === "POST" && parts.length === 5 && parts[4] === "owner-key")
        return rotateOwnerKey(env, parts[3]!);
    }
    if (
      req.method === "PUT" && parts.length === 5 && parts[0] === "api" && parts[1] === "g" && parts[3] === "games"
    ) {
      return putGame(req, env, parts[2]!, parts[4]!);
    }
    if (req.method === "GET" && parts.length === 4 && parts[0] === "api" && parts[1] === "g" && parts[3] === "stats") {
      return statsRoute(req, env, parts[2]!);
    }
    if (req.method === "POST" && parts.length === 4 && parts[0] === "api" && parts[1] === "g" && parts[3] === "owner-view") {
      return ownerViewRoute(req, env, parts[2]!);
    }
    if (isGet && parts.length === 2 && parts[0] === "assets" && parts[1] === "race.js")
      return new Response(RACE_JS, {
        headers: { "Content-Type": "text/javascript; charset=utf-8", "Cache-Control": "public, max-age=31536000, immutable", "X-Content-Type-Options": "nosniff" },
      });
    if (isGet && parts[0] === "s" && parts.length === 2) return publicPage(req, env, parts[1]!);
    if (isGet && parts[0] === "s" && parts.length === 3 && parts[2] === "all")
      return allTimeRoute(req, env, parts[1]!);
    if (isGet && (parts[0] === "j" || parts[0] === "o") && parts.length === 2)
      return appLinkPage(req, env, parts[1]!);
    if (parts[0] === "api" && parts[1] === "g" && parts.length >= 4) {
      const r = await ownerRoute(req, env, parts);
      if (r) return r;
    }
    return json({ error: "not found" }, 404);
  },
} satisfies ExportedHandler<Env>;
