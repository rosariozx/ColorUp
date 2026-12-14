export interface Env {
  DB: D1Database;
  ADMIN_TOKEN: string;
  /** HMAC key for short-lived owner all-time links; also derives the join-key encryption key. */
  OWNER_VIEW_SECRET?: string;
}

export interface PlayerResult {
  name: string;
  buyInCount: number;
  remainingChips: number;
  netCents: number;
}

export interface GamePayload {
  schema: 1;
  id: string;
  code: string;
  /** ISO-8601 timestamp, as the app sends it. */
  createdAt: string;
  tzOffsetMinutes: number;
  clientRevision: number;
  config: { startingAmount: number; chipsPerUnit: number };
  players: PlayerResult[];
}

export interface GroupRow {
  id: string;
  slug: string;
  name: string;
  currency: string;
  tz: string;
  group_key_hash: string;
  owner_key_hash: string;
  /** Encrypted join key (see joinkey.ts); null when not stored. */
  group_key_sealed?: string | null;
  public: number;
  version: number;
  created_at: number;
}
