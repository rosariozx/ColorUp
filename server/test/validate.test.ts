import { describe, expect, it } from "vitest";
import { validatePayload } from "../src/validate";
import { normName, playerKey } from "../src/names";

const ID = "123e4567-e89b-42d3-a456-426614174000";
function good(): Record<string, unknown> {
  return {
    schema: 1,
    id: ID,
    code: "ABCD",
    createdAt: "2026-12-13T10:00:00.000Z",
    tzOffsetMinutes: -480,
    clientRevision: 1,
    config: { startingAmount: 20, chipsPerUnit: 100 },
    players: [
      { name: "Ann", buyInCount: 1, remainingChips: 3000, netCents: 500 },
      { name: "Bob", buyInCount: 1, remainingChips: 1000, netCents: -500 },
    ],
  };
}
const bad = (mut: (p: any) => void) => {
  const p = good();
  mut(p);
  return validatePayload(p).ok;
};

describe("names", () => {
  it("normalises", () => {
    expect(normName("  Ann\u3000  Lee ")).toBe("Ann Lee");
    expect(playerKey("  ANN\u3000Lee ")).toBe("ann lee");
    expect(playerKey("e\u0301")).toBe("\u00e9");
  });
});

describe("validatePayload", () => {
  it("accepts a good payload and drops extras", () => {
    const p: any = good();
    p.extra = 1;
    p.players[0].extra = 2;
    p.config.extra = 3;
    const r = validatePayload(p);
    expect(r.ok).toBe(true);
    if (r.ok) {
      expect((r.value as any).extra).toBeUndefined();
      expect((r.value.players[0] as any).extra).toBeUndefined();
      expect((r.value.config as any).extra).toBeUndefined();
    }
  });
  it("rejects bad shapes", () => {
    expect(validatePayload(null).ok).toBe(false);
    expect(bad((p) => (p.schema = 2))).toBe(false);
    expect(bad((p) => (p.id = "nope"))).toBe(false);
    expect(bad((p) => (p.createdAt = "garbage"))).toBe(false);
    expect(bad((p) => (p.players = []))).toBe(false);
    expect(bad((p) => (p.config.chipsPerUnit = 0))).toBe(false);
    expect(bad((p) => (p.config.startingAmount = 0))).toBe(false);
    expect(bad((p) => (p.players[0].buyInCount = -1))).toBe(false);
    expect(bad((p) => (p.players[0].buyInCount = 1.5))).toBe(false);
    expect(bad((p) => (p.players[0].remainingChips = -1))).toBe(false);
    expect(bad((p) => (p.players[0].netCents = 1.5))).toBe(false);
    expect(bad((p) => (p.players[0].name = "   "))).toBe(false);
    expect(bad((p) => (p.players[0].name = "x".repeat(41)))).toBe(false);
    expect(bad((p) => (p.players[0].netCents = 501))).toBe(false);
  });
  it("player count 1..30", () => {
    expect(
      bad((p) => {
        p.players = Array.from({ length: 31 }, (_, i) => ({
          name: `P${i}`, buyInCount: 1, remainingChips: 0, netCents: 0,
        }));
      }),
    ).toBe(false);
    expect(
      bad((p) => {
        p.players = Array.from({ length: 30 }, (_, i) => ({
          name: `P${i}`, buyInCount: 1, remainingChips: 0, netCents: 0,
        }));
      }),
    ).toBe(true);
  });
});
