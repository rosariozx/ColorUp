import type { GamePayload } from './types';

export interface Season {
  id: string;
  name: string;
  startsOn: string;
  endsOn: string; // exclusive
}
export interface ManualSeason {
  id: number;
  name: string;
  startsOn: string;
}
export type GameLite = Pick<GamePayload, 'id' | 'createdAt' | 'tzOffsetMinutes'>;

const pad = (n: number, w = 2) => String(n).padStart(w, '0');
const year = (d: string) => Number(d.slice(0, 4));
const jan1 = (y: number) => `${pad(y, 4)}-01-01`;

/** Local calendar date of a game: createdAt shifted by its tz offset. */
export function localDate(game: Pick<GamePayload, 'createdAt' | 'tzOffsetMinutes'>): string {
  const ms = Date.parse(game.createdAt) + game.tzOffsetMinutes * 60000;
  return new Date(ms).toISOString().slice(0, 10);
}

/** Today's date ('YYYY-MM-DD') in an IANA zone. */
export function todayIn(tz: string, now: Date = new Date()): string {
  const p = new Intl.DateTimeFormat('en-CA', {
    timeZone: tz, year: 'numeric', month: '2-digit', day: '2-digit',
  }).formatToParts(now);
  const g = (t: string) => p.find((x) => x.type === t)!.value;
  return `${g('year')}-${g('month')}-${g('day')}`;
}

export function seasonsFor(
  games: Pick<GamePayload, 'createdAt' | 'tzOffsetMinutes'>[],
  manual: ManualSeason[],
  today: string,
): Season[] {
  let first = year(today);
  for (const g of games) first = Math.min(first, year(localDate(g)));
  let last = year(today);
  for (const m of manual) {
    first = Math.min(first, year(m.startsOn));
    last = Math.max(last, year(m.startsOn));
  }
  const out: Season[] = [];
  for (let y = first; y <= last; y++) {
    const ms = manual
      .filter((m) => year(m.startsOn) === y)
      .sort((a, b) => a.startsOn.localeCompare(b.startsOn) || a.id - b.id);
    const nextYear = jan1(y + 1);
    const yearlyEnd = ms.length ? ms[0].startsOn : nextYear;
    if (yearlyEnd > jan1(y)) {
      out.push({ id: String(y), name: String(y), startsOn: jan1(y), endsOn: yearlyEnd });
    }
    ms.forEach((m, i) => {
      // Duplicate start dates: earlier one is empty and skipped.
      const end = i + 1 < ms.length ? ms[i + 1].startsOn : nextYear;
      if (end > m.startsOn) {
        out.push({ id: `m${m.id}`, name: m.name, startsOn: m.startsOn, endsOn: end });
      }
    });
  }
  return out.sort((a, b) => b.startsOn.localeCompare(a.startsOn));
}

export function seasonOf(
  game: Pick<GamePayload, 'createdAt' | 'tzOffsetMinutes'>,
  seasons: Season[],
): string {
  const d = localDate(game);
  return seasons.find((s) => d >= s.startsOn && d < s.endsOn)?.id ?? String(year(d));
}

export function currentSeason(seasons: Season[], today: string): Season {
  return (
    seasons.find((s) => today >= s.startsOn && today < s.endsOn) ??
    { id: String(year(today)), name: String(year(today)), startsOn: jan1(year(today)), endsOn: jan1(year(today) + 1) }
  );
}

/** Games a new season starting on `startsOn` would take from the season containing it. */
export function previewMove<G extends Pick<GamePayload, 'createdAt' | 'tzOffsetMinutes'>>(
  games: G[],
  startsOn: string,
  seasons: Season[],
): G[] {
  const end = seasons.find((s) => startsOn >= s.startsOn && startsOn < s.endsOn)?.endsOn ?? jan1(year(startsOn) + 1);
  return games.filter((g) => {
    const d = localDate(g);
    return d >= startsOn && d < end;
  });
}
