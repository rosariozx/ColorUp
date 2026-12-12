const enc = new TextEncoder();

export function newKey(): string {
  const b = crypto.getRandomValues(new Uint8Array(32));
  let s = "";
  for (const x of b) s += String.fromCharCode(x);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

export async function hashKey(key: string): Promise<string> {
  const d = await crypto.subtle.digest("SHA-256", enc.encode(key));
  return [...new Uint8Array(d)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

/** Constant-time string comparison (lengths of hex hashes are equal). */
export function safeEqual(a: string, b: string): boolean {
  const x = enc.encode(a);
  const y = enc.encode(b);
  let diff = x.length ^ y.length;
  const n = Math.max(x.length, y.length);
  for (let i = 0; i < n; i++) diff |= (x[i] ?? 0) ^ (y[i] ?? 0);
  return diff === 0;
}

export function bearer(req: Request): string | null {
  const h = req.headers.get("Authorization");
  if (!h) return null;
  const m = /^Bearer (\S+)$/.exec(h);
  return m ? m[1]! : null;
}

export async function isAdmin(req: Request, adminToken: string | undefined): Promise<boolean> {
  const t = bearer(req);
  if (!t || !adminToken) return false;
  // Compare hashes so the comparison is constant-time and length-independent.
  return safeEqual(await hashKey(t), await hashKey(adminToken));
}

export type KeyRole = "group" | "owner" | null;

export async function roleFor(
  req: Request,
  g: { group_key_hash: string; owner_key_hash: string },
): Promise<KeyRole> {
  const t = bearer(req);
  if (!t) return null;
  const h = await hashKey(t);
  const isGroup = safeEqual(h, g.group_key_hash);
  const isOwner = safeEqual(h, g.owner_key_hash);
  return isOwner ? "owner" : isGroup ? "group" : null;
}
