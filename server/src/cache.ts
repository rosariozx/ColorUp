/** Cache API wrapper keyed on a synthetic URL; falls back to computing when unavailable. */
export async function cachedJson<T>(key: string, compute: () => Promise<T | null>, ttlSeconds = 300): Promise<T | null> {
  const cache: Cache | undefined = typeof caches !== "undefined" ? (caches as any).default : undefined;
  const req = new Request(key);
  if (cache) {
    try {
      const hit = await cache.match(req);
      if (hit) return (await hit.json()) as T;
    } catch {
      /* fall through to compute */
    }
  }
  const value = await compute();
  if (cache && value !== null) {
    try {
      await cache.put(
        req,
        new Response(JSON.stringify(value), {
          headers: { "Content-Type": "application/json", "Cache-Control": `public, max-age=${ttlSeconds}` },
        }),
      );
    } catch {
      /* caching is best effort */
    }
  }
  return value;
}

/** Bump when the Stats shape changes, so a deploy never reads entries cached by older code. */
export const STATS_SHAPE = 6;

export const statsCacheKey = (groupId: string, version: number, seasonId: string) =>
  `https://cache.internal/stats/s${STATS_SHAPE}/${groupId}/${version}/${encodeURIComponent(seasonId)}`;
