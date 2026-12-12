import { describe, it, expect } from 'vitest';
import { localDate, todayIn, seasonsFor, seasonOf, currentSeason, previewMove } from '../src/seasons';

const g = (id: string, createdAt: string, tzOffsetMinutes = 480) => ({ id, createdAt, tzOffsetMinutes });

describe('seasons', () => {
  it('season uses local start date', () => {
    // 23:30 Dec 31 local at +480 = 15:30Z
    const late = g('a', '2026-12-31T15:30:00Z');
    expect(localDate(late)).toBe('2026-12-31');
    const s = seasonsFor([late], [], '2027-03-01');
    expect(seasonOf(late, s)).toBe('2026');
    expect(seasonOf(g('b', '2026-12-31T16:30:00Z'), s)).toBe('2027');
  });

  it('current season follows the group timezone', () => {
    const now = new Date('2026-12-31T16:00:00Z');
    expect(todayIn('Asia/Taipei', now)).toBe('2027-01-01');
    expect(todayIn('America/Los_Angeles', now)).toBe('2026-12-31');
    const games = [g('a', '2026-06-01T00:00:00Z')];
    const t = todayIn('Asia/Taipei', now);
    expect(currentSeason(seasonsFor(games, [], t), t).id).toBe('2027');
    const l = todayIn('America/Los_Angeles', now);
    expect(currentSeason(seasonsFor(games, [], l), l).id).toBe('2026');
  });

  it('manual season mid-year ends at Jan 1, yearly keeps the remainder', () => {
    const s = seasonsFor([g('a', '2027-01-10T00:00:00Z')], [{ id: 3, name: 'Summer', startsOn: '2027-06-01' }], '2027-08-01');
    expect(s).toEqual([
      { id: 'm3', name: 'Summer', startsOn: '2027-06-01', endsOn: '2028-01-01' },
      { id: '2027', name: '2027', startsOn: '2027-01-01', endsOn: '2027-06-01' },
    ]);
  });

  it('manual season on Jan 1 replaces the yearly one; two manuals split', () => {
    const s = seasonsFor([], [
      { id: 1, name: 'A', startsOn: '2027-01-01' },
      { id: 2, name: 'B', startsOn: '2027-05-01' },
    ], '2027-06-01');
    expect(s.map((x) => [x.id, x.startsOn, x.endsOn])).toEqual([
      ['m2', '2027-05-01', '2028-01-01'],
      ['m1', '2027-01-01', '2027-05-01'],
    ]);
  });

  it('preview lists moved games', () => {
    const games = [g('a', '2027-02-01T00:00:00Z'), g('b', '2027-07-01T00:00:00Z'), g('c', '2027-09-01T00:00:00Z')];
    const s = seasonsFor(games, [], '2027-10-01');
    expect(previewMove(games, '2027-06-01', s).map((x) => x.id)).toEqual(['b', 'c']);
    const s2 = seasonsFor(games, [{ id: 1, name: 'X', startsOn: '2027-08-01' }], '2027-10-01');
    expect(previewMove(games, '2027-06-01', s2).map((x) => x.id)).toEqual(['b']);
  });

  it('empty group has current year only', () => {
    const s = seasonsFor([], [], '2027-04-04');
    expect(s).toEqual([{ id: '2027', name: '2027', startsOn: '2027-01-01', endsOn: '2028-01-01' }]);
    expect(currentSeason(s, '2027-04-04').id).toBe('2027');
  });

  it('yearly seasons span earliest game to today, newest first', () => {
    const s = seasonsFor([g('a', '2025-03-01T00:00:00Z')], [], '2027-01-02');
    expect(s.map((x) => x.id)).toEqual(['2027', '2026', '2025']);
  });
});
