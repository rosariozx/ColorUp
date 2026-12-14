/**
 * Join keys at rest: AES-256-GCM under a key derived (HKDF-SHA-256) from the
 * worker secret, with the group id as associated data so a sealed value only
 * opens for its own group. Format: `v1.<iv b64url>.<ciphertext b64url>`.
 */
const enc = new TextEncoder();
const dec = new TextDecoder();

const b64u = (b: Uint8Array) => {
  let s = "";
  for (const x of b) s += String.fromCharCode(x);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
};
const unb64u = (s: string) => {
  const t = s.replace(/-/g, "+").replace(/_/g, "/");
  const bin = atob(t + "=".repeat((4 - (t.length % 4)) % 4));
  return Uint8Array.from(bin, (c) => c.charCodeAt(0));
};

async function aesKey(secret: string): Promise<CryptoKey> {
  const base = await crypto.subtle.importKey("raw", enc.encode(secret), "HKDF", false, ["deriveKey"]);
  return crypto.subtle.deriveKey(
    { name: "HKDF", hash: "SHA-256", salt: new Uint8Array(0), info: enc.encode("colorup join key v1") },
    base,
    { name: "AES-GCM", length: 256 },
    false,
    ["encrypt", "decrypt"],
  );
}

export async function sealJoinKey(secret: string, groupId: string, groupKey: string): Promise<string> {
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const ct = await crypto.subtle.encrypt(
    { name: "AES-GCM", iv, additionalData: enc.encode(groupId) },
    await aesKey(secret),
    enc.encode(groupKey),
  );
  return `v1.${b64u(iv)}.${b64u(new Uint8Array(ct))}`;
}

/** The join key, or null when the value is missing, malformed, or for another group/secret. */
export async function openJoinKey(secret: string, groupId: string, sealed: string | null | undefined): Promise<string | null> {
  if (!sealed) return null;
  const m = /^v1\.([A-Za-z0-9_-]+)\.([A-Za-z0-9_-]+)$/.exec(sealed);
  if (!m) return null;
  try {
    const pt = await crypto.subtle.decrypt(
      { name: "AES-GCM", iv: unb64u(m[1]!), additionalData: enc.encode(groupId) },
      await aesKey(secret),
      unb64u(m[2]!),
    );
    return dec.decode(pt);
  } catch {
    return null;
  }
}
