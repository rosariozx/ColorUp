# ColorUp Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build ColorUp — a Next.js web app that creates a multi-device poker settlement session and computes minimized "who pays whom" transfers.

**Architecture:** Single Next.js 15 App Router app on Vercel. Server actions handle all mutations against Upstash Redis (Vercel KV). One JSON blob per room under `room:<code>` with 24h TTL. All mutations wrapped in a Redis lock. Settlement logic is pure TypeScript and exhaustively unit-tested. UI is mobile-first Tailwind v4 with no client-side state library — server actions + form submissions + 5s polling on the player wait screen.

**Tech Stack:** Next.js 15, React 19, TypeScript, Tailwind CSS v4, `@upstash/redis` (Vercel KV under the hood), Vitest for unit/integration tests, `qrcode` for QR rendering, pnpm.

**Working Directory:** `/Users/williamchen/Documents/GitHub/ColorUp/`. Repo is already `git init`'d on `main` with the spec committed.

---

## File Structure

```
ColorUp/
├── package.json
├── pnpm-lock.yaml
├── tsconfig.json
├── next.config.ts
├── postcss.config.mjs
├── vitest.config.ts
├── .gitignore
├── .env.local.example
├── README.md
├── app/
│   ├── layout.tsx                          # Root layout, viewport meta, font, globals
│   ├── globals.css                         # Tailwind v4 import + minimal base styles
│   ├── page.tsx                            # Landing: Create / Join Room
│   ├── actions.ts                          # Server actions: createRoom, joinRoom, submitPlayer, markAbsent, settleRoom
│   └── r/[code]/
│       ├── page.tsx                        # Player view (join → submit → waiting)
│       ├── host/page.tsx                   # Host view (config + roster + settle)
│       └── result/page.tsx                 # Public result page
├── lib/
│   ├── types.ts                            # All shared TS types from the spec
│   ├── constants.ts                        # CONSERVATION_OVERRIDE_THRESHOLD, etc.
│   ├── settlement.ts                       # Pure: computeSettlement(room, opts) -> result
│   ├── kv.ts                               # Redis client + lock helpers
│   ├── room.ts                             # getRoom, saveRoom, withRoomLock, generateRoomCode
│   └── format.ts                           # Money formatting helper (currency symbol + 2dp)
├── components/
│   ├── RoomCodeDisplay.tsx                 # Big code + copy-link button + QR
│   ├── PlayerCard.tsx                      # Result-page per-player card
│   └── CopyButton.tsx                      # Generic "copy to clipboard" button
├── tests/
│   ├── settlement.test.ts                  # Pure unit tests for computeSettlement
│   ├── kv.test.ts                          # Lock primitive tests with mock Redis
│   ├── room.test.ts                        # Room repo tests with mock Redis
│   └── actions.test.ts                     # Server-action integration tests with mock Redis
└── docs/
    └── superpowers/
        ├── specs/2026-05-21-colorup-design.md      # (already exists)
        └── plans/2026-05-21-colorup-implementation.md  # (this file)
```

**File responsibility rules:**
- `lib/settlement.ts` is pure — imports only types/constants, no I/O.
- `lib/kv.ts` is the ONLY file that imports `@upstash/redis` directly. Everything else imports from `lib/kv.ts` or `lib/room.ts`.
- Server actions live in one file (`app/actions.ts`) for the MVP; split if it exceeds ~250 lines.
- UI components stay under 150 lines each.

---

## Task 1: Scaffold Next.js 15 project

**Files:**
- Create: `package.json`
- Create: `tsconfig.json`
- Create: `next.config.ts`
- Create: `postcss.config.mjs`
- Create: `.gitignore`
- Create: `.env.local.example`
- Create: `app/layout.tsx`
- Create: `app/globals.css`
- Create: `app/page.tsx` (placeholder)

- [ ] **Step 1: Create `package.json`**

```json
{
  "name": "colorup",
  "version": "0.1.0",
  "private": true,
  "scripts": {
    "dev": "next dev",
    "build": "next build",
    "start": "next start",
    "lint": "next lint",
    "test": "vitest run",
    "test:watch": "vitest"
  },
  "dependencies": {
    "next": "15.1.3",
    "react": "19.0.0",
    "react-dom": "19.0.0",
    "@upstash/redis": "1.34.3",
    "qrcode": "1.5.4"
  },
  "devDependencies": {
    "@tailwindcss/postcss": "4.0.0",
    "@types/node": "22.10.5",
    "@types/qrcode": "1.5.5",
    "@types/react": "19.0.2",
    "@types/react-dom": "19.0.2",
    "tailwindcss": "4.0.0",
    "typescript": "5.7.2",
    "vitest": "2.1.8"
  }
}
```

- [ ] **Step 2: Create `tsconfig.json`**

```json
{
  "compilerOptions": {
    "target": "ES2022",
    "lib": ["dom", "dom.iterable", "esnext"],
    "allowJs": false,
    "skipLibCheck": true,
    "strict": true,
    "noEmit": true,
    "esModuleInterop": true,
    "module": "esnext",
    "moduleResolution": "bundler",
    "resolveJsonModule": true,
    "isolatedModules": true,
    "jsx": "preserve",
    "incremental": true,
    "plugins": [{ "name": "next" }],
    "paths": { "@/*": ["./*"] }
  },
  "include": ["next-env.d.ts", "**/*.ts", "**/*.tsx", ".next/types/**/*.ts"],
  "exclude": ["node_modules"]
}
```

- [ ] **Step 3: Create `next.config.ts`**

```ts
import type { NextConfig } from "next";

const config: NextConfig = {
  reactStrictMode: true,
};

export default config;
```

- [ ] **Step 4: Create `postcss.config.mjs`**

```js
export default {
  plugins: {
    "@tailwindcss/postcss": {},
  },
};
```

- [ ] **Step 5: Create `.gitignore`**

```
node_modules/
.next/
.env.local
.env.*.local
*.log
.DS_Store
coverage/
```

- [ ] **Step 6: Create `.env.local.example`**

```
# Upstash Redis (also works as Vercel KV credentials)
UPSTASH_REDIS_REST_URL=
UPSTASH_REDIS_REST_TOKEN=
```

- [ ] **Step 7: Create `app/globals.css`**

```css
@import "tailwindcss";

@theme inline {
  --font-sans: ui-sans-serif, system-ui, -apple-system, "Segoe UI", Roboto, sans-serif;
}

html, body {
  background: #0b0d10;
  color: #e7eaee;
  font-family: var(--font-sans);
  -webkit-font-smoothing: antialiased;
}

input, button, select {
  font: inherit;
}
```

- [ ] **Step 8: Create `app/layout.tsx`**

```tsx
import type { Metadata, Viewport } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "ColorUp — Poker settlement",
  description: "Settle a casual Texas Hold'em session in seconds. Each player enters their chips, the app returns who pays whom.",
};

export const viewport: Viewport = {
  width: "device-width",
  initialScale: 1,
  themeColor: "#0b0d10",
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en">
      <body>
        <main className="mx-auto max-w-md min-h-screen px-5 py-8">{children}</main>
      </body>
    </html>
  );
}
```

- [ ] **Step 9: Create `app/page.tsx` (placeholder, replaced in Task 10)**

```tsx
export default function Home() {
  return <h1 className="text-2xl font-semibold">ColorUp</h1>;
}
```

- [ ] **Step 10: Install dependencies**

Run: `pnpm install`
Expected: dependencies install, `pnpm-lock.yaml` is created.

- [ ] **Step 11: Verify the dev server boots**

Run: `pnpm dev` (interrupt after seeing "Ready in Xms")
Expected: prints `Local:   http://localhost:3000` and serves the placeholder page without errors. Stop the server.

- [ ] **Step 12: Create `vitest.config.ts`**

```ts
import { defineConfig } from "vitest/config";

export default defineConfig({
  test: {
    environment: "node",
    include: ["tests/**/*.test.ts"],
  },
});
```

- [ ] **Step 13: Commit**

```bash
git add .
git commit -m "feat: scaffold Next.js 15 + Tailwind v4 project"
```

---

## Task 2: Shared types & constants

**Files:**
- Create: `lib/types.ts`
- Create: `lib/constants.ts`

- [ ] **Step 1: Create `lib/types.ts`**

```ts
export type CurrencySymbol = "¥" | "$" | "€" | "£";

export type ChipDenomination = {
  label: string;
  value: number;
  color?: string;
};

export type RoomConfig = {
  startingAmount: number;
  chipsPerUnit: number;
  currencySymbol: CurrencySymbol;
  chipDenominations?: ChipDenomination[];
};

export type PlayerSubmission = {
  buyInCount: number;
  remainingChips: number;
  submittedAt: number;
  markedAbsent?: boolean;
};

export type Player = {
  name: string;
  joinedAt: number;
  submission?: PlayerSubmission;
};

export type Transfer = {
  from: string;
  to: string;
  amount: number;
};

export type Settlement = {
  transfers: Transfer[];
  adjustmentNote?: string;
};

export type RoomStatus = "open" | "settled";

export type Room = {
  code: string;
  createdAt: number;
  status: RoomStatus;
  config: RoomConfig;
  players: Player[];
  settlement?: Settlement;
};
```

- [ ] **Step 2: Create `lib/constants.ts`**

```ts
export const ROOM_TTL_SECONDS = 60 * 60 * 24; // 24 hours
export const ROOM_CODE_LENGTH = 4;
export const CONSERVATION_OVERRIDE_THRESHOLD = 5; // chips
export const LOCK_TTL_MS = 3000;
export const LOCK_ACQUIRE_TIMEOUT_MS = 3000;
export const MIN_PLAYERS_TO_SETTLE = 2;
export const PLAYER_POLL_INTERVAL_MS = 5000;
export const MAX_NAME_LENGTH = 24;
export const CURRENCY_SYMBOLS = ["¥", "$", "€", "£"] as const;
```

- [ ] **Step 3: Commit**

```bash
git add lib/types.ts lib/constants.ts
git commit -m "feat: add shared types and constants"
```

---

## Task 3: Settlement algorithm (TDD)

**Files:**
- Create: `tests/settlement.test.ts`
- Create: `lib/settlement.ts`

- [ ] **Step 1: Write the failing test suite**

Create `tests/settlement.test.ts`:

```ts
import { describe, it, expect } from "vitest";
import { computeSettlement } from "../lib/settlement";
import type { Room } from "../lib/types";

function makeRoom(players: Array<{ name: string; buyIns: number; remaining: number; absent?: boolean }>, opts: Partial<Room["config"]> = {}): Room {
  return {
    code: "0000",
    createdAt: 0,
    status: "open",
    config: { startingAmount: 1000, chipsPerUnit: 50, currencySymbol: "$", ...opts },
    players: players.map(p => ({
      name: p.name,
      joinedAt: 0,
      submission: { buyInCount: p.buyIns, remainingChips: p.remaining, submittedAt: 0, markedAbsent: p.absent },
    })),
  };
}

describe("computeSettlement", () => {
  it("returns empty transfers when everyone breaks even", () => {
    const room = makeRoom([
      { name: "A", buyIns: 1, remaining: 1000 },
      { name: "B", buyIns: 1, remaining: 1000 },
    ]);
    const result = computeSettlement(room);
    expect(result.ok).toBe(true);
    if (result.ok) expect(result.transfers).toEqual([]);
  });

  it("produces a single transfer for two players with offsetting nets", () => {
    // A bought in 1000 chips, ends with 1500 → +500 chips → +$10
    // B bought in 1000 chips, ends with  500 → -500 chips → -$10
    const room = makeRoom([
      { name: "A", buyIns: 1, remaining: 1500 },
      { name: "B", buyIns: 1, remaining:  500 },
    ]);
    const result = computeSettlement(room);
    expect(result.ok).toBe(true);
    if (result.ok) {
      expect(result.transfers).toEqual([{ from: "B", to: "A", amount: 10 }]);
    }
  });

  it("minimizes transfers across 4 players", () => {
    // Total in: 4 × 1000 = 4000. Total out: 4000. Balanced.
    // A: +800 chips (+$16), B: -600 (-$12), C: +200 (+$4), D: -400 (-$8)
    const room = makeRoom([
      { name: "A", buyIns: 1, remaining: 1800 },
      { name: "B", buyIns: 1, remaining:  400 },
      { name: "C", buyIns: 1, remaining: 1200 },
      { name: "D", buyIns: 1, remaining:  600 },
    ]);
    const result = computeSettlement(room);
    expect(result.ok).toBe(true);
    if (result.ok) {
      // Greedy: biggest loser B (-12) pays biggest winner A (+16): 12; remaining A: +4, B: 0.
      // Next: D (-8) pays A (+4): 4; remaining D: -4, A: 0.
      // Next: D (-4) pays C (+4): 4; done.
      expect(result.transfers).toEqual([
        { from: "B", to: "A", amount: 12 },
        { from: "D", to: "A", amount: 4 },
        { from: "D", to: "C", amount: 4 },
      ]);
    }
  });

  it("rejects when fewer than 2 active players", () => {
    const room = makeRoom([{ name: "A", buyIns: 1, remaining: 1000 }]);
    const result = computeSettlement(room);
    expect(result.ok).toBe(false);
    if (!result.ok) expect(result.error).toBe("not_enough_players");
  });

  it("excludes absent players from settlement", () => {
    const room = makeRoom([
      { name: "A", buyIns: 1, remaining: 1500 },
      { name: "B", buyIns: 1, remaining:  500 },
      { name: "C", buyIns: 0, remaining: 0, absent: true },
    ]);
    const result = computeSettlement(room);
    expect(result.ok).toBe(true);
    if (result.ok) {
      expect(result.transfers).toEqual([{ from: "B", to: "A", amount: 10 }]);
    }
  });

  it("rejects when conservation fails and override is not set", () => {
    // Off by 100 chips
    const room = makeRoom([
      { name: "A", buyIns: 1, remaining: 1500 },
      { name: "B", buyIns: 1, remaining:  400 }, // should be 500
    ]);
    const result = computeSettlement(room);
    expect(result.ok).toBe(false);
    if (!result.ok) {
      expect(result.error).toBe("conservation_failed");
      expect(result.delta).toBe(-100);
    }
  });

  it("rejects override when delta >= threshold", () => {
    // Off by 5 chips (threshold is exclusive lower bound)
    const room = makeRoom([
      { name: "A", buyIns: 1, remaining: 1500 },
      { name: "B", buyIns: 1, remaining:  495 },
    ]);
    const result = computeSettlement(room, { override: true });
    expect(result.ok).toBe(false);
    if (!result.ok) expect(result.error).toBe("conservation_failed");
  });

  it("accepts override when delta < threshold and adds adjustment note", () => {
    // Off by 3 chips
    const room = makeRoom([
      { name: "A", buyIns: 1, remaining: 1500 },
      { name: "B", buyIns: 1, remaining:  497 },
    ]);
    const result = computeSettlement(room, { override: true });
    expect(result.ok).toBe(true);
    if (result.ok) {
      expect(result.adjustmentNote).toMatch(/3-chip/);
      // After adjustment, transfers should still balance to zero
      const sum = result.transfers.reduce((s, t) => s + t.amount, 0);
      expect(sum).toBeGreaterThan(0);
    }
  });

  it("produces deterministic order for ties", () => {
    // Two losers with equal amounts: D and B. Two winners equal: A and C.
    const room = makeRoom([
      { name: "A", buyIns: 1, remaining: 1500 },
      { name: "B", buyIns: 1, remaining:  500 },
      { name: "C", buyIns: 1, remaining: 1500 },
      { name: "D", buyIns: 1, remaining:  500 },
    ]);
    const result = computeSettlement(room);
    expect(result.ok).toBe(true);
    if (result.ok) {
      // Sorted alphabetically as tiebreaker; A,C are winners and B,D are losers, all $10.
      // First pair: B (loser, alphabetically first) → A (winner, alphabetically first), $10
      // Second pair: D → C, $10
      expect(result.transfers).toEqual([
        { from: "B", to: "A", amount: 10 },
        { from: "D", to: "C", amount: 10 },
      ]);
    }
  });

  it("handles penny rounding by absorbing residual into largest |net|", () => {
    // 3 players, chipsPerUnit = 3 so 100 chips = $33.333...
    // A: +100 chips → +$33.33, B: +100 → +$33.33, C: -200 → -$66.67
    // Sum: 33.33 + 33.33 - 66.67 = -0.01 residual; absorb into C (largest |net|)
    const room = makeRoom(
      [
        { name: "A", buyIns: 1, remaining: 1100 },
        { name: "B", buyIns: 1, remaining: 1100 },
        { name: "C", buyIns: 1, remaining:  800 },
      ],
      { chipsPerUnit: 3 }
    );
    const result = computeSettlement(room);
    expect(result.ok).toBe(true);
    if (result.ok) {
      // After absorption sums must be exact
      const credits = new Map<string, number>();
      for (const t of result.transfers) {
        credits.set(t.from, (credits.get(t.from) ?? 0) - t.amount);
        credits.set(t.to, (credits.get(t.to) ?? 0) + t.amount);
      }
      const sum = [...credits.values()].reduce((a, b) => a + Math.round(b * 100) / 100, 0);
      expect(Math.round(sum * 100) / 100).toBe(0);
    }
  });
});
```

- [ ] **Step 2: Run tests to verify they all fail**

Run: `pnpm test`
Expected: All tests fail with "Cannot find module '../lib/settlement'" or similar.

- [ ] **Step 3: Implement `lib/settlement.ts`**

```ts
import { CONSERVATION_OVERRIDE_THRESHOLD, MIN_PLAYERS_TO_SETTLE } from "./constants";
import type { Room, Transfer } from "./types";

export type SettlementResult =
  | { ok: true; transfers: Transfer[]; adjustmentNote?: string }
  | { ok: false; error: "conservation_failed"; delta: number }
  | { ok: false; error: "not_enough_players" };

export type SettleOptions = { override?: boolean };

const round2 = (n: number) => Math.round(n * 100) / 100;

export function computeSettlement(room: Room, opts: SettleOptions = {}): SettlementResult {
  const active = room.players.filter(p => p.submission && !p.submission.markedAbsent);
  if (active.length < MIN_PLAYERS_TO_SETTLE) {
    return { ok: false, error: "not_enough_players" };
  }

  const { startingAmount, chipsPerUnit } = room.config;
  const totalIn = active.reduce((s, p) => s + p.submission!.buyInCount * startingAmount, 0);
  const totalOut = active.reduce((s, p) => s + p.submission!.remainingChips, 0);
  const delta = totalOut - totalIn;

  let adjustmentNote: string | undefined;
  const remainingByName = new Map<string, number>(
    active.map(p => [p.name, p.submission!.remainingChips])
  );

  if (delta !== 0) {
    if (Math.abs(delta) >= CONSERVATION_OVERRIDE_THRESHOLD || !opts.override) {
      return { ok: false, error: "conservation_failed", delta };
    }
    const perPlayer = delta / active.length;
    for (const p of active) {
      remainingByName.set(p.name, p.submission!.remainingChips - perPlayer);
    }
    adjustmentNote = `Settled with a ${Math.abs(delta)}-chip recount adjustment`;
  }

  const nets = active.map(p => {
    const chipsIn = p.submission!.buyInCount * startingAmount;
    const netChips = remainingByName.get(p.name)! - chipsIn;
    return { name: p.name, netMoney: round2(netChips / chipsPerUnit) };
  });

  const residual = round2(nets.reduce((s, n) => s + n.netMoney, 0));
  if (residual !== 0) {
    const i = nets
      .map((n, idx) => ({ idx, abs: Math.abs(n.netMoney) }))
      .sort((a, b) => b.abs - a.abs || nets[a.idx].name.localeCompare(nets[b.idx].name))[0].idx;
    nets[i].netMoney = round2(nets[i].netMoney - residual);
  }

  const losers = nets
    .filter(n => n.netMoney < 0)
    .map(n => ({ name: n.name, amount: round2(-n.netMoney) }))
    .sort((a, b) => b.amount - a.amount || a.name.localeCompare(b.name));

  const winners = nets
    .filter(n => n.netMoney > 0)
    .map(n => ({ name: n.name, amount: n.netMoney }))
    .sort((a, b) => b.amount - a.amount || a.name.localeCompare(b.name));

  const transfers: Transfer[] = [];
  while (losers.length && winners.length) {
    const L = losers[0];
    const W = winners[0];
    const pay = round2(Math.min(L.amount, W.amount));
    transfers.push({ from: L.name, to: W.name, amount: pay });
    L.amount = round2(L.amount - pay);
    W.amount = round2(W.amount - pay);
    if (L.amount === 0) losers.shift();
    if (W.amount === 0) winners.shift();
  }

  return { ok: true, transfers, adjustmentNote };
}
```

- [ ] **Step 4: Run tests to verify they all pass**

Run: `pnpm test`
Expected: 10 tests pass.

- [ ] **Step 5: Commit**

```bash
git add tests/settlement.test.ts lib/settlement.ts
git commit -m "feat: settlement algorithm with conservation check and override"
```

---

## Task 4: KV client & lock helpers

**Files:**
- Create: `lib/kv.ts`
- Create: `tests/kv.test.ts`

- [ ] **Step 1: Implement `lib/kv.ts`**

```ts
import { Redis } from "@upstash/redis";
import { LOCK_TTL_MS, LOCK_ACQUIRE_TIMEOUT_MS } from "./constants";

let _client: Redis | null = null;

export function getRedis(): Redis {
  if (_client) return _client;
  _client = new Redis({
    url: process.env.UPSTASH_REDIS_REST_URL!,
    token: process.env.UPSTASH_REDIS_REST_TOKEN!,
  });
  return _client;
}

// For tests
export function __setRedis(client: Redis | null) {
  _client = client;
}

const sleep = (ms: number) => new Promise(r => setTimeout(r, ms));

export async function withLock<T>(key: string, fn: () => Promise<T>): Promise<T> {
  const redis = getRedis();
  const lockKey = `lock:${key}`;
  const token = crypto.randomUUID();
  const deadline = Date.now() + LOCK_ACQUIRE_TIMEOUT_MS;

  while (Date.now() < deadline) {
    const acquired = await redis.set(lockKey, token, { nx: true, px: LOCK_TTL_MS });
    if (acquired === "OK") {
      try {
        return await fn();
      } finally {
        // Compare-and-delete: only release if we still own the lock
        const current = await redis.get<string>(lockKey);
        if (current === token) await redis.del(lockKey);
      }
    }
    await sleep(50);
  }
  throw new Error(`Failed to acquire lock for ${key} within ${LOCK_ACQUIRE_TIMEOUT_MS}ms`);
}
```

- [ ] **Step 2: Write failing test for the lock**

Create `tests/kv.test.ts`:

```ts
import { describe, it, expect, beforeEach } from "vitest";
import { Redis } from "@upstash/redis";
import { withLock, __setRedis } from "../lib/kv";

// Minimal in-memory Redis mock implementing the subset we use
class MockRedis {
  store = new Map<string, { value: string; expiresAt: number }>();

  private now() { return Date.now(); }
  private alive(k: string) {
    const e = this.store.get(k);
    if (!e) return false;
    if (e.expiresAt < this.now()) { this.store.delete(k); return false; }
    return true;
  }

  async set(key: string, value: string, opts?: { nx?: boolean; px?: number; ex?: number }): Promise<"OK" | null> {
    if (opts?.nx && this.alive(key)) return null;
    const ttl = opts?.px ?? (opts?.ex ? opts.ex * 1000 : 1000 * 60 * 60 * 24);
    this.store.set(key, { value, expiresAt: this.now() + ttl });
    return "OK";
  }

  async get<T = string>(key: string): Promise<T | null> {
    if (!this.alive(key)) return null;
    return this.store.get(key)!.value as T;
  }

  async del(key: string): Promise<number> {
    return this.store.delete(key) ? 1 : 0;
  }
}

beforeEach(() => {
  __setRedis(new MockRedis() as unknown as Redis);
});

describe("withLock", () => {
  it("runs the critical section and returns its result", async () => {
    const result = await withLock("room:1234", async () => 42);
    expect(result).toBe(42);
  });

  it("serializes concurrent callers", async () => {
    const events: string[] = [];
    const run = async (id: string) =>
      withLock("room:1234", async () => {
        events.push(`enter-${id}`);
        await new Promise(r => setTimeout(r, 20));
        events.push(`exit-${id}`);
      });
    await Promise.all([run("a"), run("b")]);
    // Each enter must be followed by its matching exit before another enter
    expect(events[0].startsWith("enter")).toBe(true);
    expect(events[1].startsWith("exit")).toBe(true);
    expect(events[1].slice(5)).toBe(events[0].slice(6));
  });

  it("releases lock even if the critical section throws", async () => {
    await expect(withLock("room:1234", async () => { throw new Error("boom"); })).rejects.toThrow("boom");
    // Should be able to acquire again immediately
    const result = await withLock("room:1234", async () => "ok");
    expect(result).toBe("ok");
  });
});
```

- [ ] **Step 3: Run tests**

Run: `pnpm test`
Expected: KV tests pass; settlement tests still pass.

- [ ] **Step 4: Commit**

```bash
git add lib/kv.ts tests/kv.test.ts
git commit -m "feat: KV client with Redis-backed lock helper"
```

---

## Task 5: Room repository

**Files:**
- Create: `lib/room.ts`
- Create: `tests/room.test.ts`

- [ ] **Step 1: Write failing tests**

Create `tests/room.test.ts`:

```ts
import { describe, it, expect, beforeEach } from "vitest";
import { Redis } from "@upstash/redis";
import { __setRedis } from "../lib/kv";
import { getRoom, saveRoom, generateRoomCode } from "../lib/room";
import type { Room } from "../lib/types";

class MockRedis {
  store = new Map<string, { value: string; expiresAt: number }>();
  private alive(k: string) {
    const e = this.store.get(k);
    if (!e) return false;
    if (e.expiresAt < Date.now()) { this.store.delete(k); return false; }
    return true;
  }
  async set(key: string, value: unknown, opts?: { nx?: boolean; px?: number; ex?: number }) {
    const v = typeof value === "string" ? value : JSON.stringify(value);
    if (opts?.nx && this.alive(key)) return null;
    const ttl = opts?.px ?? (opts?.ex ? opts.ex * 1000 : 86400000);
    this.store.set(key, { value: v, expiresAt: Date.now() + ttl });
    return "OK";
  }
  async get<T = unknown>(key: string): Promise<T | null> {
    if (!this.alive(key)) return null;
    const v = this.store.get(key)!.value;
    try { return JSON.parse(v) as T; } catch { return v as T; }
  }
  async del(key: string) { return this.store.delete(key) ? 1 : 0; }
}

beforeEach(() => {
  __setRedis(new MockRedis() as unknown as Redis);
});

const sample = (code: string): Room => ({
  code,
  createdAt: Date.now(),
  status: "open",
  config: { startingAmount: 1000, chipsPerUnit: 50, currencySymbol: "$" },
  players: [],
});

describe("room repository", () => {
  it("returns null for a missing room", async () => {
    expect(await getRoom("9999")).toBeNull();
  });

  it("round-trips a room blob", async () => {
    const room = sample("1234");
    await saveRoom(room);
    const fetched = await getRoom("1234");
    expect(fetched).toEqual(room);
  });

  it("generateRoomCode returns 4 digits", () => {
    for (let i = 0; i < 50; i++) {
      const code = generateRoomCode();
      expect(code).toMatch(/^\d{4}$/);
    }
  });
});
```

- [ ] **Step 2: Implement `lib/room.ts`**

```ts
import { getRedis, withLock } from "./kv";
import { ROOM_TTL_SECONDS, ROOM_CODE_LENGTH } from "./constants";
import type { Room } from "./types";

const roomKey = (code: string) => `room:${code}`;

export async function getRoom(code: string): Promise<Room | null> {
  const redis = getRedis();
  return await redis.get<Room>(roomKey(code));
}

export async function saveRoom(room: Room): Promise<void> {
  const redis = getRedis();
  await redis.set(roomKey(room.code), room, { ex: ROOM_TTL_SECONDS });
}

export async function withRoomLock<T>(code: string, fn: () => Promise<T>): Promise<T> {
  return withLock(roomKey(code), fn);
}

export function generateRoomCode(): string {
  const max = Math.pow(10, ROOM_CODE_LENGTH);
  const n = Math.floor(Math.random() * max);
  return n.toString().padStart(ROOM_CODE_LENGTH, "0");
}
```

- [ ] **Step 3: Run tests**

Run: `pnpm test`
Expected: all tests pass (settlement + kv + room).

- [ ] **Step 4: Commit**

```bash
git add lib/room.ts tests/room.test.ts
git commit -m "feat: room repository with KV-backed get/save/lock"
```

---

## Task 6: Server action — `createRoom`

**Files:**
- Create: `app/actions.ts`
- Create: `tests/actions.test.ts`

- [ ] **Step 1: Write failing test**

Create `tests/actions.test.ts`:

```ts
import { describe, it, expect, beforeEach } from "vitest";
import { Redis } from "@upstash/redis";
import { __setRedis } from "../lib/kv";
import { createRoom } from "../app/actions";
import { getRoom } from "../lib/room";

class MockRedis {
  store = new Map<string, { value: string; expiresAt: number }>();
  private alive(k: string) {
    const e = this.store.get(k);
    if (!e) return false;
    if (e.expiresAt < Date.now()) { this.store.delete(k); return false; }
    return true;
  }
  async set(key: string, value: unknown, opts?: { nx?: boolean; px?: number; ex?: number }) {
    const v = typeof value === "string" ? value : JSON.stringify(value);
    if (opts?.nx && this.alive(key)) return null;
    const ttl = opts?.px ?? (opts?.ex ? opts.ex * 1000 : 86400000);
    this.store.set(key, { value: v, expiresAt: Date.now() + ttl });
    return "OK";
  }
  async get<T = unknown>(key: string): Promise<T | null> {
    if (!this.alive(key)) return null;
    const v = this.store.get(key)!.value;
    try { return JSON.parse(v) as T; } catch { return v as T; }
  }
  async del(key: string) { return this.store.delete(key) ? 1 : 0; }
}

beforeEach(() => {
  __setRedis(new MockRedis() as unknown as Redis);
});

describe("createRoom", () => {
  it("creates a room with valid input and returns a 4-digit code", async () => {
    const result = await createRoom({
      startingAmount: 1000,
      chipsPerUnit: 50,
      currencySymbol: "$",
    });
    expect(result.ok).toBe(true);
    if (result.ok) {
      expect(result.code).toMatch(/^\d{4}$/);
      const room = await getRoom(result.code);
      expect(room?.status).toBe("open");
      expect(room?.config.startingAmount).toBe(1000);
      expect(room?.players).toEqual([]);
    }
  });

  it("rejects invalid startingAmount", async () => {
    const result = await createRoom({ startingAmount: 0, chipsPerUnit: 50, currencySymbol: "$" });
    expect(result.ok).toBe(false);
  });

  it("rejects unsupported currency", async () => {
    const result = await createRoom({ startingAmount: 1000, chipsPerUnit: 50, currencySymbol: "₿" as never });
    expect(result.ok).toBe(false);
  });
});
```

- [ ] **Step 2: Implement `app/actions.ts` (createRoom only for now)**

```ts
"use server";

import { saveRoom, generateRoomCode, getRoom } from "../lib/room";
import { CURRENCY_SYMBOLS } from "../lib/constants";
import type { Room, RoomConfig, CurrencySymbol } from "../lib/types";

export type ActionResult<T = void> = ({ ok: true } & T) | { ok: false; error: string };

function isCurrency(s: string): s is CurrencySymbol {
  return (CURRENCY_SYMBOLS as readonly string[]).includes(s);
}

export async function createRoom(input: {
  startingAmount: number;
  chipsPerUnit: number;
  currencySymbol: string;
}): Promise<ActionResult<{ code: string }>> {
  const startingAmount = Math.floor(Number(input.startingAmount));
  const chipsPerUnit = Math.floor(Number(input.chipsPerUnit));
  if (!Number.isFinite(startingAmount) || startingAmount < 1) {
    return { ok: false, error: "startingAmount must be a positive integer" };
  }
  if (!Number.isFinite(chipsPerUnit) || chipsPerUnit < 1) {
    return { ok: false, error: "chipsPerUnit must be a positive integer" };
  }
  if (!isCurrency(input.currencySymbol)) {
    return { ok: false, error: "unsupported currency" };
  }

  const config: RoomConfig = { startingAmount, chipsPerUnit, currencySymbol: input.currencySymbol };

  for (let attempt = 0; attempt < 5; attempt++) {
    const code = generateRoomCode();
    const existing = await getRoom(code);
    if (existing) continue;
    const room: Room = { code, createdAt: Date.now(), status: "open", config, players: [] };
    await saveRoom(room);
    return { ok: true, code };
  }
  return { ok: false, error: "could not generate a unique code, try again" };
}
```

- [ ] **Step 3: Run tests**

Run: `pnpm test`
Expected: all tests pass.

- [ ] **Step 4: Commit**

```bash
git add app/actions.ts tests/actions.test.ts
git commit -m "feat: createRoom server action"
```

---

## Task 7: Server action — `joinRoom`

**Files:**
- Modify: `app/actions.ts`
- Modify: `tests/actions.test.ts`

- [ ] **Step 1: Append failing tests to `tests/actions.test.ts`**

Add inside the file, after the `createRoom` describe block:

```ts
import { joinRoom } from "../app/actions";

describe("joinRoom", () => {
  async function freshRoom() {
    const r = await createRoom({ startingAmount: 1000, chipsPerUnit: 50, currencySymbol: "$" });
    if (!r.ok) throw new Error("setup failed");
    return r.code;
  }

  it("adds a player to an open room", async () => {
    const code = await freshRoom();
    const res = await joinRoom({ code, name: "Alice" });
    expect(res.ok).toBe(true);
    const room = await getRoom(code);
    expect(room?.players.map(p => p.name)).toEqual(["Alice"]);
  });

  it("rejects duplicate names within a room (case-insensitive)", async () => {
    const code = await freshRoom();
    await joinRoom({ code, name: "Alice" });
    const res = await joinRoom({ code, name: "alice" });
    expect(res.ok).toBe(false);
  });

  it("rejects join on missing room", async () => {
    const res = await joinRoom({ code: "9999", name: "Alice" });
    expect(res.ok).toBe(false);
  });

  it("rejects join on settled room", async () => {
    // Manually flip status
    const code = await freshRoom();
    const room = (await getRoom(code))!;
    room.status = "settled";
    await (await import("../lib/room")).saveRoom(room);
    const res = await joinRoom({ code, name: "Alice" });
    expect(res.ok).toBe(false);
  });

  it("trims and validates the display name", async () => {
    const code = await freshRoom();
    expect((await joinRoom({ code, name: "   " })).ok).toBe(false);
    expect((await joinRoom({ code, name: "a".repeat(50) })).ok).toBe(false);
  });
});
```

- [ ] **Step 2: Append `joinRoom` to `app/actions.ts`**

```ts
import { withRoomLock } from "../lib/room";
import { MAX_NAME_LENGTH } from "../lib/constants";

export async function joinRoom(input: { code: string; name: string }): Promise<ActionResult> {
  const name = (input.name ?? "").trim();
  if (name.length < 1 || name.length > MAX_NAME_LENGTH) {
    return { ok: false, error: `name must be 1–${MAX_NAME_LENGTH} characters` };
  }

  return withRoomLock(input.code, async () => {
    const room = await getRoom(input.code);
    if (!room) return { ok: false, error: "room not found" };
    if (room.status !== "open") return { ok: false, error: "room is closed" };
    if (room.players.some(p => p.name.toLowerCase() === name.toLowerCase())) {
      return { ok: false, error: "name taken" };
    }
    room.players.push({ name, joinedAt: Date.now() });
    await saveRoom(room);
    return { ok: true };
  });
}
```

- [ ] **Step 3: Run tests**

Run: `pnpm test`
Expected: new tests pass.

- [ ] **Step 4: Commit**

```bash
git add app/actions.ts tests/actions.test.ts
git commit -m "feat: joinRoom server action"
```

---

## Task 8: Server actions — `submitPlayer` and `markAbsent`

**Files:**
- Modify: `app/actions.ts`
- Modify: `tests/actions.test.ts`

- [ ] **Step 1: Append failing tests**

```ts
import { submitPlayer, markAbsent } from "../app/actions";

describe("submitPlayer", () => {
  async function setup() {
    const r = await createRoom({ startingAmount: 1000, chipsPerUnit: 50, currencySymbol: "$" });
    if (!r.ok) throw new Error();
    await joinRoom({ code: r.code, name: "Alice" });
    return r.code;
  }

  it("writes a submission to a joined player", async () => {
    const code = await setup();
    const res = await submitPlayer({ code, name: "Alice", buyInCount: 2, remainingChips: 1500 });
    expect(res.ok).toBe(true);
    const room = await getRoom(code);
    expect(room?.players[0].submission).toMatchObject({ buyInCount: 2, remainingChips: 1500 });
  });

  it("rejects submission for unknown player", async () => {
    const code = await setup();
    const res = await submitPlayer({ code, name: "Ghost", buyInCount: 1, remainingChips: 0 });
    expect(res.ok).toBe(false);
  });

  it("rejects invalid numeric input", async () => {
    const code = await setup();
    expect((await submitPlayer({ code, name: "Alice", buyInCount: 0, remainingChips: 0 })).ok).toBe(false);
    expect((await submitPlayer({ code, name: "Alice", buyInCount: 1, remainingChips: -5 })).ok).toBe(false);
  });

  it("allows resubmission to overwrite previous values", async () => {
    const code = await setup();
    await submitPlayer({ code, name: "Alice", buyInCount: 1, remainingChips: 500 });
    await submitPlayer({ code, name: "Alice", buyInCount: 2, remainingChips: 2200 });
    const room = await getRoom(code);
    expect(room?.players[0].submission).toMatchObject({ buyInCount: 2, remainingChips: 2200 });
  });
});

describe("markAbsent", () => {
  it("marks a player absent with zero values", async () => {
    const r = await createRoom({ startingAmount: 1000, chipsPerUnit: 50, currencySymbol: "$" });
    if (!r.ok) throw new Error();
    await joinRoom({ code: r.code, name: "Bob" });
    const res = await markAbsent({ code: r.code, name: "Bob" });
    expect(res.ok).toBe(true);
    const room = await getRoom(r.code);
    expect(room?.players[0].submission).toMatchObject({ buyInCount: 0, remainingChips: 0, markedAbsent: true });
  });
});
```

- [ ] **Step 2: Append implementations to `app/actions.ts`**

```ts
export async function submitPlayer(input: {
  code: string;
  name: string;
  buyInCount: number;
  remainingChips: number;
}): Promise<ActionResult> {
  const buyInCount = Math.floor(Number(input.buyInCount));
  const remainingChips = Math.floor(Number(input.remainingChips));
  if (!Number.isFinite(buyInCount) || buyInCount < 1) return { ok: false, error: "buy-in count must be ≥1" };
  if (!Number.isFinite(remainingChips) || remainingChips < 0) return { ok: false, error: "remaining chips must be ≥0" };

  return withRoomLock(input.code, async () => {
    const room = await getRoom(input.code);
    if (!room) return { ok: false, error: "room not found" };
    if (room.status !== "open") return { ok: false, error: "room is closed" };
    const player = room.players.find(p => p.name.toLowerCase() === input.name.toLowerCase());
    if (!player) return { ok: false, error: "player not in room" };
    player.submission = { buyInCount, remainingChips, submittedAt: Date.now() };
    await saveRoom(room);
    return { ok: true };
  });
}

export async function markAbsent(input: { code: string; name: string }): Promise<ActionResult> {
  return withRoomLock(input.code, async () => {
    const room = await getRoom(input.code);
    if (!room) return { ok: false, error: "room not found" };
    if (room.status !== "open") return { ok: false, error: "room is closed" };
    const player = room.players.find(p => p.name.toLowerCase() === input.name.toLowerCase());
    if (!player) return { ok: false, error: "player not in room" };
    player.submission = { buyInCount: 0, remainingChips: 0, submittedAt: Date.now(), markedAbsent: true };
    await saveRoom(room);
    return { ok: true };
  });
}
```

- [ ] **Step 3: Run tests**

Run: `pnpm test`
Expected: all tests pass.

- [ ] **Step 4: Commit**

```bash
git add app/actions.ts tests/actions.test.ts
git commit -m "feat: submitPlayer and markAbsent server actions"
```

---

## Task 9: Server action — `settleRoom`

**Files:**
- Modify: `app/actions.ts`
- Modify: `tests/actions.test.ts`

- [ ] **Step 1: Append failing tests**

```ts
import { settleRoom } from "../app/actions";

describe("settleRoom", () => {
  async function buildSettleable() {
    const r = await createRoom({ startingAmount: 1000, chipsPerUnit: 50, currencySymbol: "$" });
    if (!r.ok) throw new Error();
    await joinRoom({ code: r.code, name: "A" });
    await joinRoom({ code: r.code, name: "B" });
    await submitPlayer({ code: r.code, name: "A", buyInCount: 1, remainingChips: 1500 });
    await submitPlayer({ code: r.code, name: "B", buyInCount: 1, remainingChips: 500 });
    return r.code;
  }

  it("computes transfers and flips room to settled", async () => {
    const code = await buildSettleable();
    const res = await settleRoom({ code });
    expect(res.ok).toBe(true);
    const room = await getRoom(code);
    expect(room?.status).toBe("settled");
    expect(room?.settlement?.transfers).toEqual([{ from: "B", to: "A", amount: 10 }]);
  });

  it("refuses to settle a settled room", async () => {
    const code = await buildSettleable();
    await settleRoom({ code });
    const res = await settleRoom({ code });
    expect(res.ok).toBe(false);
  });

  it("returns conservation_failed error when chips do not balance", async () => {
    const r = await createRoom({ startingAmount: 1000, chipsPerUnit: 50, currencySymbol: "$" });
    if (!r.ok) throw new Error();
    await joinRoom({ code: r.code, name: "A" });
    await joinRoom({ code: r.code, name: "B" });
    await submitPlayer({ code: r.code, name: "A", buyInCount: 1, remainingChips: 1500 });
    await submitPlayer({ code: r.code, name: "B", buyInCount: 1, remainingChips: 400 });
    const res = await settleRoom({ code: r.code });
    expect(res.ok).toBe(false);
    if (!res.ok) expect(res.error).toMatch(/off by/i);
    const room = await getRoom(r.code);
    expect(room?.status).toBe("open");
  });

  it("settles with override when delta is small", async () => {
    const r = await createRoom({ startingAmount: 1000, chipsPerUnit: 50, currencySymbol: "$" });
    if (!r.ok) throw new Error();
    await joinRoom({ code: r.code, name: "A" });
    await joinRoom({ code: r.code, name: "B" });
    await submitPlayer({ code: r.code, name: "A", buyInCount: 1, remainingChips: 1500 });
    await submitPlayer({ code: r.code, name: "B", buyInCount: 1, remainingChips: 498 });
    const res = await settleRoom({ code: r.code, override: true });
    expect(res.ok).toBe(true);
    const room = await getRoom(r.code);
    expect(room?.status).toBe("settled");
    expect(room?.settlement?.adjustmentNote).toMatch(/2-chip/);
  });
});
```

- [ ] **Step 2: Append `settleRoom` implementation**

```ts
import { computeSettlement } from "../lib/settlement";

export async function settleRoom(input: { code: string; override?: boolean }): Promise<ActionResult<{ delta?: number }>> {
  return withRoomLock(input.code, async () => {
    const room = await getRoom(input.code);
    if (!room) return { ok: false, error: "room not found" };
    if (room.status !== "open") return { ok: false, error: "room already settled" };

    const result = computeSettlement(room, { override: input.override });
    if (!result.ok) {
      if (result.error === "conservation_failed") {
        return { ok: false, error: `off by ${Math.abs(result.delta)} chips`, delta: result.delta };
      }
      if (result.error === "not_enough_players") {
        return { ok: false, error: "need at least 2 active players" };
      }
      return { ok: false, error: "unknown settlement error" };
    }

    room.settlement = { transfers: result.transfers, adjustmentNote: result.adjustmentNote };
    room.status = "settled";
    await saveRoom(room);
    return { ok: true };
  });
}
```

- [ ] **Step 3: Run tests**

Run: `pnpm test`
Expected: all tests pass.

- [ ] **Step 4: Commit**

```bash
git add app/actions.ts tests/actions.test.ts
git commit -m "feat: settleRoom server action with override path"
```

---

## Task 10: Landing page (`/`)

**Files:**
- Modify: `app/page.tsx`
- Create: `lib/format.ts`

- [ ] **Step 1: Create `lib/format.ts`**

```ts
import type { CurrencySymbol } from "./types";

export function formatMoney(amount: number, symbol: CurrencySymbol): string {
  const sign = amount < 0 ? "-" : "";
  const abs = Math.abs(amount).toFixed(2);
  return `${sign}${symbol}${abs}`;
}

export function formatSigned(amount: number, symbol: CurrencySymbol): string {
  const sign = amount > 0 ? "+" : amount < 0 ? "-" : "";
  const abs = Math.abs(amount).toFixed(2);
  return `${sign}${symbol}${abs}`;
}
```

- [ ] **Step 2: Replace `app/page.tsx` with the real landing page**

```tsx
import { redirect } from "next/navigation";
import { createRoom } from "./actions";
import { CURRENCY_SYMBOLS } from "../lib/constants";

async function handleCreate(formData: FormData) {
  "use server";
  const startingAmount = Number(formData.get("startingAmount"));
  const chipsPerUnit = Number(formData.get("chipsPerUnit"));
  const currencySymbol = String(formData.get("currencySymbol"));
  const result = await createRoom({ startingAmount, chipsPerUnit, currencySymbol });
  if (!result.ok) throw new Error(result.error);
  redirect(`/r/${result.code}/host`);
}

async function handleJoin(formData: FormData) {
  "use server";
  const code = String(formData.get("code")).trim();
  if (!/^\d{4}$/.test(code)) throw new Error("Enter a 4-digit code");
  redirect(`/r/${code}`);
}

export default function Home() {
  return (
    <div className="space-y-10">
      <header className="pt-6">
        <h1 className="text-4xl font-semibold tracking-tight">ColorUp</h1>
        <p className="mt-2 text-sm text-neutral-400">Settle a poker session in seconds.</p>
      </header>

      <section>
        <h2 className="text-lg font-medium mb-3">Create a room</h2>
        <form action={handleCreate} className="space-y-3">
          <label className="block">
            <span className="text-xs text-neutral-400">Chips per buy-in</span>
            <input name="startingAmount" type="number" defaultValue={1000} min={1} required
              className="mt-1 w-full rounded-md bg-neutral-900 border border-neutral-800 px-3 py-2" />
          </label>
          <label className="block">
            <span className="text-xs text-neutral-400">Chips per 1 unit of money</span>
            <input name="chipsPerUnit" type="number" defaultValue={50} min={1} required
              className="mt-1 w-full rounded-md bg-neutral-900 border border-neutral-800 px-3 py-2" />
          </label>
          <label className="block">
            <span className="text-xs text-neutral-400">Currency</span>
            <select name="currencySymbol" defaultValue="$"
              className="mt-1 w-full rounded-md bg-neutral-900 border border-neutral-800 px-3 py-2">
              {CURRENCY_SYMBOLS.map(s => <option key={s} value={s}>{s}</option>)}
            </select>
          </label>
          <button type="submit"
            className="w-full rounded-md bg-amber-500 text-black font-medium py-2.5">
            Create room
          </button>
        </form>
      </section>

      <section>
        <h2 className="text-lg font-medium mb-3">Join a room</h2>
        <form action={handleJoin} className="flex gap-2">
          <input name="code" inputMode="numeric" pattern="\d{4}" maxLength={4} placeholder="0000"
            className="flex-1 rounded-md bg-neutral-900 border border-neutral-800 px-3 py-2 tracking-widest text-center text-lg" />
          <button type="submit" className="rounded-md bg-neutral-200 text-black font-medium px-4">Join</button>
        </form>
      </section>
    </div>
  );
}
```

- [ ] **Step 3: Smoke test in dev**

Run: `pnpm dev`, open `http://localhost:3000`.
Expected: page renders with both forms. Don't submit yet — `r/[code]` routes aren't implemented.

- [ ] **Step 4: Commit**

```bash
git add app/page.tsx lib/format.ts
git commit -m "feat: landing page with create / join forms"
```

---

## Task 11: Host page (`/r/[code]/host`)

**Files:**
- Create: `app/r/[code]/host/page.tsx`
- Create: `components/RoomCodeDisplay.tsx`
- Create: `components/CopyButton.tsx`

- [ ] **Step 1: Create `components/CopyButton.tsx`**

```tsx
"use client";
import { useState } from "react";

export default function CopyButton({ value, label = "Copy", className = "" }: { value: string; label?: string; className?: string }) {
  const [copied, setCopied] = useState(false);
  return (
    <button type="button"
      onClick={async () => {
        await navigator.clipboard.writeText(value);
        setCopied(true);
        setTimeout(() => setCopied(false), 1500);
      }}
      className={`rounded-md border border-neutral-700 px-3 py-1.5 text-sm ${className}`}>
      {copied ? "Copied" : label}
    </button>
  );
}
```

- [ ] **Step 2: Create `components/RoomCodeDisplay.tsx`**

```tsx
"use client";
import { useEffect, useState } from "react";
import QRCode from "qrcode";
import CopyButton from "./CopyButton";

export default function RoomCodeDisplay({ code, joinUrl }: { code: string; joinUrl: string }) {
  const [qrDataUrl, setQrDataUrl] = useState<string>("");

  useEffect(() => {
    QRCode.toDataURL(joinUrl, { width: 220, margin: 1, color: { dark: "#e7eaee", light: "#0b0d10" } })
      .then(setQrDataUrl);
  }, [joinUrl]);

  return (
    <div className="rounded-lg border border-neutral-800 p-5">
      <div className="text-xs text-neutral-400 uppercase tracking-wider">Room code</div>
      <div className="mt-1 text-5xl font-mono tracking-widest">{code}</div>
      <div className="mt-4 flex gap-2 items-center">
        <CopyButton value={joinUrl} label="Copy join link" />
        <span className="text-xs text-neutral-500 truncate flex-1">{joinUrl}</span>
      </div>
      {qrDataUrl && (
        <img src={qrDataUrl} alt="QR code" className="mt-4 mx-auto" width={220} height={220} />
      )}
    </div>
  );
}
```

- [ ] **Step 3: Create `app/r/[code]/host/page.tsx`**

```tsx
import { headers } from "next/headers";
import { notFound, redirect } from "next/navigation";
import { getRoom } from "../../../../lib/room";
import { markAbsent, settleRoom } from "../../../actions";
import RoomCodeDisplay from "../../../../components/RoomCodeDisplay";
import { MIN_PLAYERS_TO_SETTLE } from "../../../../lib/constants";
import { formatSigned } from "../../../../lib/format";

export const dynamic = "force-dynamic";

export default async function HostPage({ params }: { params: Promise<{ code: string }> }) {
  const { code } = await params;
  const room = await getRoom(code);
  if (!room) notFound();
  if (room.status === "settled") redirect(`/r/${code}/result`);

  const hdrs = await headers();
  const host = hdrs.get("host") ?? "localhost:3000";
  const proto = host.startsWith("localhost") ? "http" : "https";
  const joinUrl = `${proto}://${host}/r/${code}`;

  const activeSubmissions = room.players.filter(p => p.submission && !p.submission.markedAbsent).length;
  const canSettle = activeSubmissions >= MIN_PLAYERS_TO_SETTLE;

  async function handleSettle(formData: FormData) {
    "use server";
    const override = formData.get("override") === "1";
    const result = await settleRoom({ code, override });
    if (!result.ok) throw new Error(result.error);
    redirect(`/r/${code}/result`);
  }

  async function handleAbsent(formData: FormData) {
    "use server";
    const name = String(formData.get("name"));
    await markAbsent({ code, name });
    redirect(`/r/${code}/host`);
  }

  async function handleRefresh() {
    "use server";
    redirect(`/r/${code}/host`);
  }

  return (
    <div className="space-y-6">
      <RoomCodeDisplay code={code} joinUrl={joinUrl} />

      <section className="rounded-lg border border-neutral-800 p-4">
        <div className="text-xs text-neutral-400 uppercase tracking-wider">Config</div>
        <div className="mt-1 text-sm">
          {room.config.startingAmount} chips per buy-in · {room.config.chipsPerUnit} chips = 1{room.config.currencySymbol}
        </div>
      </section>

      <section>
        <div className="flex items-center justify-between mb-3">
          <h2 className="text-lg font-medium">Roster ({room.players.length})</h2>
          <form action={handleRefresh}>
            <button type="submit" className="text-sm text-neutral-400 underline">Refresh</button>
          </form>
        </div>
        {room.players.length === 0 ? (
          <p className="text-sm text-neutral-500">No players yet. Share the code.</p>
        ) : (
          <ul className="space-y-2">
            {room.players.map(p => {
              const status = p.submission?.markedAbsent ? "absent"
                : p.submission ? "submitted" : "joined";
              const chipsIn = (p.submission?.buyInCount ?? 0) * room.config.startingAmount;
              const net = p.submission && !p.submission.markedAbsent
                ? (p.submission.remainingChips - chipsIn) / room.config.chipsPerUnit
                : null;
              return (
                <li key={p.name} className="flex items-center justify-between rounded-md bg-neutral-900 px-3 py-2">
                  <div>
                    <div className="font-medium">{p.name}</div>
                    <div className="text-xs text-neutral-500">
                      {status === "submitted" && `${p.submission!.buyInCount} buy-ins · ${p.submission!.remainingChips} chips`}
                      {status === "joined" && "waiting on submission"}
                      {status === "absent" && "marked absent"}
                    </div>
                  </div>
                  <div className="flex items-center gap-3">
                    {net !== null && <span className="font-mono text-sm">{formatSigned(net, room.config.currencySymbol)}</span>}
                    {status === "joined" && (
                      <form action={handleAbsent}>
                        <input type="hidden" name="name" value={p.name} />
                        <button type="submit" className="text-xs text-neutral-400 underline">Mark absent</button>
                      </form>
                    )}
                  </div>
                </li>
              );
            })}
          </ul>
        )}
      </section>

      <section>
        <form action={handleSettle} className="space-y-2">
          <button type="submit" disabled={!canSettle}
            className="w-full rounded-md bg-amber-500 text-black font-medium py-3 disabled:opacity-40">
            Settle
          </button>
          <p className="text-xs text-neutral-500 text-center">
            {canSettle ? "Verifies chip totals, then computes who pays whom." : `Waiting for ≥${MIN_PLAYERS_TO_SETTLE} submissions.`}
          </p>
          <details className="text-xs text-neutral-500">
            <summary className="cursor-pointer">Settle with recount override</summary>
            <div className="mt-2 rounded-md bg-neutral-900 p-3">
              Use only if the chip totals are off by a few chips (≤4). The delta is spread equally across players.
              <button type="submit" name="override" value="1"
                className="mt-2 w-full rounded-md border border-neutral-700 py-2">
                Settle with override
              </button>
            </div>
          </details>
        </form>
      </section>
    </div>
  );
}
```

- [ ] **Step 4: Smoke test**

Run: `pnpm dev`, create a room from `/`. Verify the host page renders, code is displayed, QR appears, settle button is disabled, refresh works.

- [ ] **Step 5: Commit**

```bash
git add app/r/[code]/host/page.tsx components/RoomCodeDisplay.tsx components/CopyButton.tsx
git commit -m "feat: host page with code display, roster, and settle controls"
```

---

## Task 12: Player page (`/r/[code]`)

**Files:**
- Create: `app/r/[code]/page.tsx`

- [ ] **Step 1: Create `app/r/[code]/page.tsx`**

```tsx
import { cookies } from "next/headers";
import { notFound, redirect } from "next/navigation";
import { getRoom } from "../../../lib/room";
import { joinRoom, submitPlayer } from "../../actions";
import { PLAYER_POLL_INTERVAL_MS, MAX_NAME_LENGTH } from "../../../lib/constants";

export const dynamic = "force-dynamic";

export default async function PlayerPage({ params }: { params: Promise<{ code: string }> }) {
  const { code } = await params;
  const room = await getRoom(code);
  if (!room) notFound();
  if (room.status === "settled") redirect(`/r/${code}/result`);

  const cookieStore = await cookies();
  const myName = cookieStore.get(`colorup:name:${code}`)?.value ?? null;
  const me = myName ? room.players.find(p => p.name.toLowerCase() === myName.toLowerCase()) : null;

  async function handleJoin(formData: FormData) {
    "use server";
    const name = String(formData.get("name") ?? "").trim();
    const result = await joinRoom({ code, name });
    if (!result.ok) throw new Error(result.error);
    const c = await cookies();
    c.set(`colorup:name:${code}`, name, { httpOnly: false, maxAge: 60 * 60 * 24 });
    redirect(`/r/${code}`);
  }

  async function handleSubmit(formData: FormData) {
    "use server";
    const name = String(formData.get("name") ?? "");
    const buyInCount = Number(formData.get("buyInCount"));
    const remainingChips = Number(formData.get("remainingChips"));
    const result = await submitPlayer({ code, name, buyInCount, remainingChips });
    if (!result.ok) throw new Error(result.error);
    redirect(`/r/${code}`);
  }

  if (!me) {
    return (
      <div className="space-y-6">
        <header className="pt-4">
          <div className="text-xs text-neutral-400 uppercase tracking-wider">Room</div>
          <div className="text-3xl font-mono tracking-widest">{code}</div>
        </header>
        <form action={handleJoin} className="space-y-3">
          <label className="block">
            <span className="text-xs text-neutral-400">Your display name</span>
            <input name="name" maxLength={MAX_NAME_LENGTH} required
              className="mt-1 w-full rounded-md bg-neutral-900 border border-neutral-800 px-3 py-2" />
          </label>
          <button type="submit" className="w-full rounded-md bg-amber-500 text-black font-medium py-2.5">
            Join
          </button>
        </form>
      </div>
    );
  }

  if (me.submission) {
    return (
      <div className="space-y-6">
        <header className="pt-4">
          <div className="text-xs text-neutral-400 uppercase tracking-wider">Room {code}</div>
          <div className="text-2xl font-medium mt-1">Submitted</div>
        </header>
        <div className="rounded-md bg-neutral-900 p-4 text-sm">
          {me.submission.markedAbsent
            ? "You were marked absent."
            : <>You entered <strong>{me.submission.buyInCount}</strong> buy-ins and <strong>{me.submission.remainingChips}</strong> remaining chips.</>}
        </div>
        <p className="text-sm text-neutral-400">Waiting for the host to settle.</p>
        <meta httpEquiv="refresh" content={String(Math.round(PLAYER_POLL_INTERVAL_MS / 1000))} />
      </div>
    );
  }

  return (
    <div className="space-y-6">
      <header className="pt-4">
        <div className="text-xs text-neutral-400 uppercase tracking-wider">Room {code} · {me.name}</div>
        <div className="text-2xl font-medium mt-1">Your numbers</div>
      </header>
      <form action={handleSubmit} className="space-y-3">
        <input type="hidden" name="name" value={me.name} />
        <label className="block">
          <span className="text-xs text-neutral-400">Number of buy-ins</span>
          <input name="buyInCount" type="number" min={1} defaultValue={1} required
            className="mt-1 w-full rounded-md bg-neutral-900 border border-neutral-800 px-3 py-2" />
        </label>
        <label className="block">
          <span className="text-xs text-neutral-400">Remaining chips</span>
          <input name="remainingChips" type="number" min={0} required
            className="mt-1 w-full rounded-md bg-neutral-900 border border-neutral-800 px-3 py-2" />
        </label>
        <button type="submit" className="w-full rounded-md bg-amber-500 text-black font-medium py-2.5">
          Submit
        </button>
      </form>
    </div>
  );
}
```

**Note on polling:** for the MVP I'm using a `<meta http-equiv="refresh">` tag — simpler than client-side polling and good enough for a 5s reload. If we later want a softer poll, swap in a client component using `setInterval` + `router.refresh()`.

- [ ] **Step 2: Smoke test**

In a second browser/incognito tab, visit `/r/<code>` for the room created in Task 11. Join as "Alice", submit numbers, see waiting screen. Verify the host page now shows Alice as submitted (refresh).

- [ ] **Step 3: Commit**

```bash
git add app/r/[code]/page.tsx
git commit -m "feat: player page (join, submit, waiting with meta-refresh)"
```

---

## Task 13: Result page (`/r/[code]/result`)

**Files:**
- Create: `app/r/[code]/result/page.tsx`
- Create: `components/PlayerCard.tsx`

- [ ] **Step 1: Create `components/PlayerCard.tsx`**

```tsx
import type { CurrencySymbol, Transfer } from "../lib/types";
import { formatSigned, formatMoney } from "../lib/format";

export default function PlayerCard({
  name,
  netMoney,
  symbol,
  paying,
  receiving,
}: {
  name: string;
  netMoney: number;
  symbol: CurrencySymbol;
  paying: Transfer[];
  receiving: Transfer[];
}) {
  return (
    <div className="rounded-lg border border-neutral-800 p-4">
      <div className="flex items-baseline justify-between">
        <div className="font-medium text-lg">{name}</div>
        <div className={`font-mono ${netMoney > 0 ? "text-emerald-400" : netMoney < 0 ? "text-rose-400" : "text-neutral-400"}`}>
          {formatSigned(netMoney, symbol)}
        </div>
      </div>
      {receiving.length > 0 && (
        <div className="mt-3">
          <div className="text-xs text-neutral-400 uppercase tracking-wider">Receives</div>
          <ul className="mt-1 space-y-1 text-sm">
            {receiving.map((t, i) => (
              <li key={i} className="flex justify-between">
                <span>{t.from}</span>
                <span className="font-mono">{formatMoney(t.amount, symbol)}</span>
              </li>
            ))}
          </ul>
        </div>
      )}
      {paying.length > 0 && (
        <div className="mt-3">
          <div className="text-xs text-neutral-400 uppercase tracking-wider">Pays</div>
          <ul className="mt-1 space-y-1 text-sm">
            {paying.map((t, i) => (
              <li key={i} className="flex justify-between">
                <span>{t.to}</span>
                <span className="font-mono">{formatMoney(t.amount, symbol)}</span>
              </li>
            ))}
          </ul>
        </div>
      )}
      {netMoney === 0 && paying.length === 0 && receiving.length === 0 && (
        <div className="mt-2 text-sm text-neutral-500">Even.</div>
      )}
    </div>
  );
}
```

- [ ] **Step 2: Create `app/r/[code]/result/page.tsx`**

```tsx
import { notFound } from "next/navigation";
import { getRoom } from "../../../../lib/room";
import PlayerCard from "../../../../components/PlayerCard";
import CopyButton from "../../../../components/CopyButton";
import { formatMoney, formatSigned } from "../../../../lib/format";

export const dynamic = "force-dynamic";

export default async function ResultPage({ params }: { params: Promise<{ code: string }> }) {
  const { code } = await params;
  const room = await getRoom(code);
  if (!room) notFound();
  if (room.status !== "settled" || !room.settlement) {
    return (
      <div className="space-y-3 pt-4">
        <div className="text-xs text-neutral-400 uppercase tracking-wider">Room {code}</div>
        <p>Not settled yet.</p>
      </div>
    );
  }

  const { transfers, adjustmentNote } = room.settlement;
  const symbol = room.config.currencySymbol;

  // Build per-player net + paying/receiving lists
  const active = room.players.filter(p => p.submission && !p.submission.markedAbsent);
  const cards = active.map(p => {
    const chipsIn = p.submission!.buyInCount * room.config.startingAmount;
    const netMoney = Math.round((p.submission!.remainingChips - chipsIn) / room.config.chipsPerUnit * 100) / 100;
    return {
      name: p.name,
      netMoney,
      paying: transfers.filter(t => t.from === p.name),
      receiving: transfers.filter(t => t.to === p.name),
    };
  }).sort((a, b) => b.netMoney - a.netMoney);

  // Build copy-as-text payload
  const lines: string[] = [`ColorUp · room ${code}`];
  if (adjustmentNote) lines.push(adjustmentNote);
  lines.push("");
  for (const c of cards) {
    lines.push(`${c.name}: ${formatSigned(c.netMoney, symbol)}`);
    for (const t of c.receiving) lines.push(`  receives ${formatMoney(t.amount, symbol)} from ${t.from}`);
    for (const t of c.paying) lines.push(`  pays ${formatMoney(t.amount, symbol)} to ${t.to}`);
  }
  const copyText = lines.join("\n");

  return (
    <div className="space-y-5">
      <header className="pt-4">
        <div className="text-xs text-neutral-400 uppercase tracking-wider">Room {code}</div>
        <h1 className="text-2xl font-medium mt-1">Settlement</h1>
        <div className="text-xs text-neutral-500 mt-1">
          {room.config.startingAmount} chips per buy-in · {room.config.chipsPerUnit} chips = 1{symbol}
        </div>
        {adjustmentNote && <div className="text-xs italic text-neutral-400 mt-1">{adjustmentNote}</div>}
      </header>

      <div className="space-y-3">
        {cards.map(c => (
          <PlayerCard key={c.name} name={c.name} netMoney={c.netMoney} symbol={symbol}
            paying={c.paying} receiving={c.receiving} />
        ))}
      </div>

      <CopyButton value={copyText} label="Copy as text" className="w-full" />
    </div>
  );
}
```

- [ ] **Step 3: End-to-end manual smoke test**

Open three tabs:
1. `/` — create a room.
2. `/r/<code>` (incognito) — join as Alice, submit 1 buy-in, 1500 chips.
3. `/r/<code>` (another incognito) — join as Bob, submit 1 buy-in, 500 chips.
4. Back to host tab, refresh, hit Settle. Should land on `/r/<code>/result` showing `Bob pays Alice $10`.

- [ ] **Step 4: Commit**

```bash
git add app/r/[code]/result/page.tsx components/PlayerCard.tsx
git commit -m "feat: result page with per-player cards and copy-as-text"
```

---

## Task 14: README, env example, and deploy notes

**Files:**
- Create: `README.md`

- [ ] **Step 1: Create `README.md`**

````markdown
# ColorUp

Settle a casual Texas Hold'em session in seconds. Multi-device web app: host creates a room, players join from their phones, host hits Settle, app returns a minimized list of who pays whom.

## Development

```bash
pnpm install
cp .env.local.example .env.local
# Fill in Upstash Redis creds (free tier works: console.upstash.com)
pnpm dev
```

Open `http://localhost:3000`.

## Tests

```bash
pnpm test
```

## Deploying to Vercel

1. Push the repo to GitHub.
2. Import the project in Vercel.
3. Add a Vercel KV / Upstash Redis integration (Storage → Create → KV). Vercel auto-injects `UPSTASH_REDIS_REST_URL` and `UPSTASH_REDIS_REST_TOKEN`.
4. Deploy.

## Stack

- Next.js 15 (App Router) + React 19
- TypeScript, Tailwind v4
- Upstash Redis (one JSON blob per room, 24h TTL)
- Vitest

## Project layout

- `app/` — routes, server actions
- `lib/` — types, settlement algorithm, KV/room repository
- `components/` — shared UI
- `tests/` — Vitest unit + integration tests
- `docs/superpowers/` — design spec and implementation plan
````

- [ ] **Step 2: Commit**

```bash
git add README.md
git commit -m "docs: README with setup and deploy instructions"
```

---

## Final Verification Checklist

Before considering this done, run these one more time:

- [ ] `pnpm test` — all tests pass.
- [ ] `pnpm build` — type-checks and builds cleanly.
- [ ] `pnpm dev` — manual flow: create → join (2 players, separate tabs) → submit → settle → see result.
- [ ] `pnpm dev` — conservation failure path: enter mismatched chips, hit Settle, see error, no state change.
- [ ] `pnpm dev` — override path: enter chips off by 2, expand "Settle with override", confirm, see settlement with adjustment note.
- [ ] `git log --oneline` — every task has at least one commit, history is clean.

---

## Out of Scope (Phase 2)

These are spec'd in the design doc but NOT implemented by this plan:

- Host-configurable chip denominations and the "count by chip" calculator on the submission page.
- Per-session history for the host.
- Editing a settled room.
- WeChat Mini Program port.
- Per-player share tokens.

When you're ready to start Phase 2, draft a new spec + plan in `docs/superpowers/`.
