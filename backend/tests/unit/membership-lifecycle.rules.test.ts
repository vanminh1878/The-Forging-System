import { describe, expect, it } from 'vitest';
import { endingOf, periodFrom } from '../../src/modules/memberships/membership.rules';

describe('package ending (MJOB-01)', () => {
  const open = {
    endDate: '2026-11-10',
    totalSessions: 36,
    usedSessions: 10,
    expireOnZero: true,
    awaitingCoach: false,
  };

  it('stays open through its last day and expires the day after', () => {
    expect(endingOf(open, '2026-11-09')).toBeNull();
    expect(endingOf(open, '2026-11-10')).toBeNull();
    expect(endingOf(open, '2026-11-11')).toBe('EXPIRED');
  });

  it('completes when the last session is used', () => {
    expect(endingOf({ ...open, usedSessions: 35 }, '2026-11-01')).toBeNull();
    expect(endingOf({ ...open, usedSessions: 36 }, '2026-11-01')).toBe('COMPLETED');
    expect(endingOf({ ...open, usedSessions: 37 }, '2026-11-01')).toBe('COMPLETED');
  });

  it('keeps a used-up package open while the coach still has to grade a session', () => {
    expect(endingOf({ ...open, usedSessions: 36, awaitingCoach: true }, '2026-11-01')).toBeNull();
    // Past the end date nothing can be given back any more.
    expect(endingOf({ ...open, usedSessions: 36, awaitingCoach: true }, '2026-11-11')).toBe('EXPIRED');
  });

  it('never ends a package that does not expire on zero, or has no limit', () => {
    expect(endingOf({ ...open, usedSessions: 36, expireOnZero: false }, '2026-11-01')).toBeNull();
    expect(
      endingOf({ ...open, endDate: null, totalSessions: null, usedSessions: 999 }, '2099-01-01'),
    ).toBeNull();
  });

  it('starts a queued package today and keeps its length', () => {
    const planned = { startDate: '2026-12-01', endDate: '2026-12-30' };
    expect(periodFrom(planned, '2026-11-10')).toEqual({ startDate: '2026-11-10', endDate: '2026-12-09' });
    expect(periodFrom(planned, '2026-12-01')).toEqual(planned);
    expect(periodFrom(planned, '2026-12-03')).toEqual({ startDate: '2026-12-03', endDate: '2027-01-01' });
    expect(periodFrom({ startDate: '2026-12-01', endDate: null }, '2026-11-10')).toEqual({
      startDate: '2026-11-10',
      endDate: null,
    });
  });
});
