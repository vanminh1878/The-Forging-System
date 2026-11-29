import { describe, expect, it } from 'vitest';
import {
  PRIZE_PLACES,
  prizeFor,
  samePrizes,
  seasonBounds,
} from '../../src/modules/leaderboard/leaderboard.rules';

const prizes = { top1: 'Nhất', top2: 'Nhì', top3: 'Ba', top10: 'Top mười' };

describe('prizeFor', () => {
  it('gives places 1-3 their own prize and places 4-10 the shared one', () => {
    expect([1, 2, 3, 4, 10].map((p) => prizeFor(p, prizes))).toEqual([
      'Nhất',
      'Nhì',
      'Ba',
      'Top mười',
      'Top mười',
    ]);
  });

  it('gives nothing outside the winning places', () => {
    expect(prizeFor(0, prizes)).toBeNull();
    expect(prizeFor(PRIZE_PLACES + 1, prizes)).toBeNull();
  });

  it('keeps an unannounced prize empty instead of borrowing another one', () => {
    expect(prizeFor(2, { ...prizes, top2: null })).toBeNull();
  });
});

describe('samePrizes', () => {
  it('compares every place group', () => {
    expect(samePrizes(prizes, { ...prizes })).toBe(true);
    for (const key of ['top1', 'top2', 'top3', 'top10'] as const) {
      expect(samePrizes(prizes, { ...prizes, [key]: null })).toBe(false);
    }
  });
});

describe('seasonBounds', () => {
  it('runs from 1 January to 1 January of the next year', () => {
    expect(seasonBounds(2026)).toEqual({ startDate: '2026-01-01', endDate: '2027-01-01' });
  });
});
