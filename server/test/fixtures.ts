import type { GamePayload } from "../src/types";

export const NAMES = ["Alice", "Sam", "Priya", "Marcus", "Leo", "Nina"] as const;
const N = null;
/** Per-game nets in dollars, 12 games from 2027-01-03 every 7 days; null = absent. */
export const NETS: Record<string, (number | null)[]> = {
  Alice: [40, -12, 25, 8, N, 30, -20, 15, 22, -8, 18, 10],
  Sam: [16, 20, -15, 12, 25, -10, 8, -6, 10, 14, -4, 22],
  Priya: [-8, 6, 10, -20, -12, 14, N, 18, -10, 6, 12, -14],
  Marcus: [-24, -30, 12, -8, 10, -26, 14, -22, N, -18, 8, -6],
  Leo: [-24, 10, -22, 8, -18, N, -12, -5, -12, 6, -28, -12],
  Nina: [N, 6, -10, N, -5, -8, 10, N, -10, N, -6, 0],
};
/** Season buy-in totals. */
export const BUYINS: Record<string, number> = { Alice: 14, Sam: 13, Priya: 15, Marcus: 24, Leo: 19, Nina: 8 };

const STARTING = 50;
const CPU = 100;

export function gameId(n: number): string {
  return `00000000-0000-4000-8000-${String(n).padStart(12, "0")}`;
}

function mk(n: number, createdAt: string, rows: { name: string; net: number; buyIns: number }[]): GamePayload {
  return {
    schema: 1,
    id: gameId(n),
    code: `G${n}`,
    createdAt,
    tzOffsetMinutes: 480,
    clientRevision: 1,
    config: { startingAmount: STARTING, chipsPerUnit: CPU },
    players: rows.map((r) => ({
      name: r.name,
      buyInCount: r.buyIns,
      remainingChips: (r.net + r.buyIns * STARTING) * CPU,
      netCents: r.net * 100,
    })),
  };
}

/** The 12 games of season 2027. */
export function season2027(): GamePayload[] {
  const extra: Record<string, number> = {};
  const playedCount: Record<string, number> = {};
  for (const n of NAMES) {
    playedCount[n] = NETS[n]!.filter((v) => v !== null).length;
    extra[n] = BUYINS[n]! - playedCount[n]!;
  }
  const out: GamePayload[] = [];
  for (let g = 0; g < 12; g++) {
    const rows: { name: string; net: number; buyIns: number }[] = [];
    for (const n of NAMES) {
      const v = NETS[n]![g];
      if (v === null || v === undefined) continue;
      const base = Math.floor(BUYINS[n]! / playedCount[n]!);
      const rem = BUYINS[n]! % playedCount[n]!;
      // index of this game among the player's played games
      const idx = NETS[n]!.slice(0, g).filter((x) => x !== null).length;
      rows.push({ name: n, net: v, buyIns: base + (idx < rem ? 1 : 0) });
    }
    const d = new Date(Date.UTC(2027, 0, 3 + 7 * g, 12, 0, 0));
    out.push(mk(100 + g, d.toISOString(), rows));
  }
  return out;
}

/** One game each in 2025 and 2026 whose nets equal those seasons' totals (dollars). */
export function earlierSeasons(): GamePayload[] {
  const t = (nets: number[]) => NAMES.map((name, i) => ({ name, net: nets[i]!, buyIns: 1 }));
  return [
    mk(1, "2025-06-01T12:00:00.000Z", t([120, -40, -60, 30, -50, 0])),
    mk(2, "2026-06-01T12:00:00.000Z", t([180, 90, -30, -160, -80, 0])),
  ];
}
