/**
 * Pure rules of the yearly DP leaderboard (no I/O) so they can be unit tested in isolation.
 */

/** Positions shown by default, and the most a client may ask for. */
export const DEFAULT_TOP = 10;
export const MAX_TOP = 50;

/**
 * Ledger sources that never count towards the yearly DP. The opening balance is
 * DP carried over from before the app, not earned in the season.
 */
export const EXCLUDED_SOURCES = ['OPENING'] as const;

/**
 * Member statuses that can be ranked. A FROZEN member stays in: a package that ran out before the
 * season closed does not take away the DP earned during the year. INACTIVE members are out.
 */
export const RANKED_STATUSES = ['ACTIVE', 'FROZEN'] as const;

export const PRIZE_MAX_LENGTH = 200;
export const REASON_MIN_LENGTH = 3;
export const REASON_MAX_LENGTH = 500;

/** The prizes of a season; null while none is announced. `top10` is for places 4 to 10. */
export interface SeasonPrizes {
  top1: string | null;
  top2: string | null;
  top3: string | null;
  top10: string | null;
}

export function samePrizes(a: SeasonPrizes, b: SeasonPrizes): boolean {
  return a.top1 === b.top1 && a.top2 === b.top2 && a.top3 === b.top3 && a.top10 === b.top10;
}

/** Places that win a prize; matches the check on leaderboard_season_winners.rank_position. */
export const PRIZE_PLACES = 10;

/** The prize of a place: 1st, 2nd and 3rd have their own, places 4 to 10 share `top10`. */
export function prizeFor(position: number, prizes: SeasonPrizes): string | null {
  if (position < 1 || position > PRIZE_PLACES) return null;
  if (position === 1) return prizes.top1;
  if (position === 2) return prizes.top2;
  if (position === 3) return prizes.top3;
  return prizes.top10;
}

/** A season is the calendar year [1 January, 1 January of the next year) in the academy's timezone. */
export function seasonBounds(year: number): { startDate: string; endDate: string } {
  return { startDate: `${year}-01-01`, endDate: `${year + 1}-01-01` };
}

export interface DpTotal {
  memberId: string;
  fullName: string;
  dpTotal: number;
}

export type Ranked<T extends DpTotal> = T & { position: number };

/**
 * Competition ranking ("1224"): members on the same DP share a position and the
 * next position skips the tied ones. Members without positive DP are not ranked.
 * Ties are listed by name, then id, so the order is stable between calls.
 */
export function rankByDp<T extends DpTotal>(rows: readonly T[]): Ranked<T>[] {
  const sorted = rows
    .filter((r) => r.dpTotal > 0)
    .sort((a, b) => b.dpTotal - a.dpTotal || a.fullName.localeCompare(b.fullName, 'vi') || a.memberId.localeCompare(b.memberId));
  const out: Ranked<T>[] = [];
  sorted.forEach((row, i) => {
    const position = i > 0 && sorted[i - 1].dpTotal === row.dpTotal ? out[i - 1].position : i + 1;
    out.push({ ...row, position });
  });
  return out;
}

/** Stored winners in board order: by place, then name, then id (the same tie order as the board). */
export function inBoardOrder<T extends { position: number; fullName: string; memberId: string }>(
  rows: readonly T[],
): T[] {
  return [...rows].sort(
    (a, b) =>
      a.position - b.position ||
      a.fullName.localeCompare(b.fullName, 'vi') ||
      a.memberId.localeCompare(b.memberId),
  );
}

/** Everyone whose position is within the top N, so a tie on the last place keeps all tied members. */
export function withinTop<T extends DpTotal>(ranked: readonly Ranked<T>[], top: number): Ranked<T>[] {
  return ranked.filter((r) => r.position <= top);
}
