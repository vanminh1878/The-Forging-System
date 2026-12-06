import { describe, expect, it } from 'vitest';
import {
  endingOf,
  inactivityOf,
  latestDate,
  periodFrom,
} from '../../src/modules/memberships/membership.rules';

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

describe('inactivity period (MJOB-03)', () => {
  const at = (today: string, anchor = '2025-11-20', warnDays = 30) =>
    inactivityOf({ anchor, today, months: 12, warnDays });

  it('takes the latest sign of life', () => {
    expect(latestDate('2025-01-01', null, '2025-03-01', '2025-02-01')).toBe('2025-03-01');
    expect(latestDate('2025-01-01', null, null)).toBe('2025-01-01');
  });

  it('waits, warns inside the window and turns inactive on the deadline', () => {
    expect(at('2026-10-20').step).toBe('WAIT');
    expect(at('2026-10-21')).toEqual({ step: 'WARN', deadline: '2026-11-20', daysLeft: 30 });
    expect(at('2026-11-19')).toEqual({ step: 'WARN', deadline: '2026-11-20', daysLeft: 1 });
    expect(at('2026-11-20').step).toBe('INACTIVATE');
    expect(at('2027-05-01').step).toBe('INACTIVATE');
  });

  it('does not warn when the window is zero', () => {
    expect(at('2026-11-19', '2025-11-20', 0).step).toBe('WAIT');
  });

  it('uses calendar months across a leap day', () => {
    expect(at('2025-02-27', '2024-02-29').step).toBe('WARN');
    expect(at('2025-02-28', '2024-02-29')).toMatchObject({ step: 'INACTIVATE', deadline: '2025-02-28' });
  });
});
