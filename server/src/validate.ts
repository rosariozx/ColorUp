import { normName } from "./names";
import type { GamePayload, PlayerResult } from "./types";

export const MAX_BODY_BYTES = 32 * 1024;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export const isUuid = (s: unknown): s is string => typeof s === "string" && UUID.test(s);

export type Result<T> = { ok: true; value: T } | { ok: false; error: string };

const isObj = (v: unknown): v is Record<string, unknown> =>
  typeof v === "object" && v !== null && !Array.isArray(v);
const isCount = (v: unknown): v is number => Number.isSafeInteger(v) && (v as number) >= 0;
const fail = (error: string): Result<never> => ({ ok: false, error });

/** Validates and returns a sanitized copy; unknown fields are dropped. */
export function validatePayload(raw: unknown): Result<GamePayload> {
  if (!isObj(raw)) return fail("body must be an object");
  if (raw.schema !== 1) return fail("schema must be 1");
  if (!isUuid(raw.id)) return fail("id must be a UUID");
  if (typeof raw.code !== "string" || raw.code.length < 1 || raw.code.length > 40) return fail("bad code");
  if (typeof raw.createdAt !== "string" || raw.createdAt.length > 40 || Number.isNaN(Date.parse(raw.createdAt)))
    return fail("bad createdAt");
  if (!Number.isSafeInteger(raw.tzOffsetMinutes) || Math.abs(raw.tzOffsetMinutes as number) > 24 * 60)
    return fail("bad tzOffsetMinutes");
  if (!isCount(raw.clientRevision)) return fail("bad clientRevision");

  const cfg = raw.config;
  if (!isObj(cfg)) return fail("config required");
  if (typeof cfg.startingAmount !== "number" || !Number.isFinite(cfg.startingAmount) || cfg.startingAmount < 1)
    return fail("startingAmount must be >= 1");
  if (typeof cfg.chipsPerUnit !== "number" || !Number.isFinite(cfg.chipsPerUnit) || cfg.chipsPerUnit <= 0)
    return fail("chipsPerUnit must be > 0");

  if (!Array.isArray(raw.players) || raw.players.length < 1 || raw.players.length > 30)
    return fail("players must have 1-30 entries");
  const players: PlayerResult[] = [];
  let sum = 0;
  for (const p of raw.players) {
    if (!isObj(p)) return fail("bad player");
    if (typeof p.name !== "string") return fail("bad player name");
    const name = normName(p.name);
    if (name.length < 1 || name.length > 40) return fail("player name must be 1-40 chars");
    if (!isCount(p.buyInCount)) return fail("bad buyInCount");
    if (!isCount(p.remainingChips)) return fail("bad remainingChips");
    if (!Number.isSafeInteger(p.netCents)) return fail("bad netCents");
    if (Math.abs(p.netCents as number) > 1e12) return fail("netCents out of range");
    sum += p.netCents as number;
    players.push({
      name,
      buyInCount: p.buyInCount,
      remainingChips: p.remainingChips,
      netCents: p.netCents as number,
    });
  }
  if (sum !== 0) return fail("netCents must sum to 0");

  return {
    ok: true,
    value: {
      schema: 1,
      id: raw.id,
      code: raw.code,
      createdAt: raw.createdAt,
      tzOffsetMinutes: raw.tzOffsetMinutes as number,
      clientRevision: raw.clientRevision,
      config: { startingAmount: cfg.startingAmount, chipsPerUnit: cfg.chipsPerUnit },
      players,
    },
  };
}
