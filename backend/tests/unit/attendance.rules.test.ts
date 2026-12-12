import { describe, expect, it } from 'vitest';
import {
  decideAcademyResult,
  decideReview,
  hasStarted,
  isAcademySession,
  isOnTime,
  nextNote,
  sessionDp,
} from '../../src/modules/attendance/attendance.rules';
import type { AttendanceState, ReviewVerdict } from '../../src/modules/attendance/attendance.rules';

const state = (
  status: AttendanceState['status'],
  checkedIn: boolean,
  hasMembership = checkedIn,
): AttendanceState => ({
  status,
  checkedIn,
  hasMembership,
});
const absent: ReviewVerdict = { present: false };
const done = (completionPercent: number): ReviewVerdict => ({ present: true, completionPercent });

describe('decideReview (ATT-03, ATT-04)', () => {
  it.each([
    // status, checked in, verdict, next status, charge
    ['UPCOMING', false, absent, 'ABSENT', null],
    ['AWAITING_COACH', true, absent, 'ABSENT', 'REFUND'],
    ['CONFIRMED_FAIL', true, absent, 'ABSENT', 'REFUND'],
    ['ABSENT', true, absent, 'ABSENT', null],
    ['ABSENT', false, absent, 'ABSENT', null],
    ['AWAITING_COACH', true, done(100), 'CONFIRMED_PASS', null],
    ['AWAITING_COACH', true, done(40), 'CONFIRMED_FAIL', null],
    ['CONFIRMED_FAIL', true, done(80), 'CONFIRMED_PASS', null],
    ['ABSENT', true, done(80), 'CONFIRMED_PASS', 'RECHARGE'],
    ['ABSENT', true, done(0), 'CONFIRMED_FAIL', 'RECHARGE'],
  ] as const)('%s (checked in: %s), %o -> %s, %s', (status, checkedIn, verdict, next, charge) => {
    expect(decideReview(state(status, checkedIn), verdict, 70)).toEqual({ ok: true, status: next, charge });
  });

  it.each([
    [69, 'CONFIRMED_FAIL'],
    [70, 'CONFIRMED_PASS'],
    [71, 'CONFIRMED_PASS'],
  ])('%i%% against a threshold of 70 is %s', (percent, status) => {
    expect(decideReview(state('AWAITING_COACH', true), done(percent), 70)).toMatchObject({ status });
  });

  it('never moves money for a check-in without a package', () => {
    expect(decideReview(state('AWAITING_COACH', true, false), absent, 70)).toMatchObject({ charge: null });
    expect(decideReview(state('ABSENT', true, false), done(90), 70)).toMatchObject({ charge: null });
  });

  it.each([absent, done(100)])('a passed session is final (%o)', (verdict) => {
    expect(decideReview(state('CONFIRMED_PASS', true), verdict, 70)).toEqual({
      ok: false,
      reason: 'ALREADY_PASSED',
    });
  });

  it.each(['UPCOMING', 'ABSENT'] as const)('%s without a check-in cannot be marked present', (status) => {
    expect(decideReview(state(status, false), done(100), 70)).toEqual({
      ok: false,
      reason: 'NOT_CHECKED_IN',
    });
  });
});

describe('hasStarted', () => {
  const start = new Date('2026-03-04T11:30:00Z');
  it('opens exactly at the start time', () => {
    expect(hasStarted(start, new Date(start.getTime() - 1))).toBe(false);
    expect(hasStarted(start, start)).toBe(true);
    expect(hasStarted(start, new Date(start.getTime() + 1))).toBe(true);
  });
});

describe('isOnTime', () => {
  const start = new Date('2026-03-04T11:30:00Z');
  const after = (ms: number) => new Date(start.getTime() + ms);
  it('allows the grace minutes and nothing more', () => {
    expect(isOnTime(after(-1), start, 0)).toBe(true);
    expect(isOnTime(start, start, 0)).toBe(true);
    expect(isOnTime(after(1), start, 0)).toBe(false);
    expect(isOnTime(after(300_000), start, 5)).toBe(true);
    expect(isOnTime(after(300_001), start, 5)).toBe(false);
  });
});

describe('sessionDp (DP V2)', () => {
  const rules = { onTimeDp: 5, drillDp: 10, attitudeDp: 5 };
  it.each([
    [60, true, 55],
    [60, false, 50],
    [65, true, 60],
    [70, true, 65],
    [100, false, 90],
    [150, true, 145],
  ])('maximum %i, on time %s -> %i without attitude', (maxDp, onTime, dp) => {
    expect(sessionDp({ maxDp, onTime, ...rules })).toBe(dp);
  });

  it('never awards a negative completion part', () => {
    expect(sessionDp({ maxDp: 10, onTime: false, ...rules })).toBe(10);
  });
});

describe('isAcademySession', () => {
  it('covers the academy type and exam sessions', () => {
    expect(isAcademySession('ACADEMY', false)).toBe(true);
    expect(isAcademySession('GROUP', true)).toBe(true);
    expect(isAcademySession('GROUP', false)).toBe(false);
  });
});

describe('decideAcademyResult (ATD-03)', () => {
  const none = { status: 'CONFIRMED_PASS' as const, result: null };

  it('needs a confirmed pass first', () => {
    for (const status of ['UPCOMING', 'AWAITING_COACH', 'CONFIRMED_FAIL', 'ABSENT'] as const) {
      for (const passed of [true, false]) {
        expect(decideAcademyResult({ status, result: null }, passed)).toEqual({
          ok: false,
          reason: 'NOT_CONFIRMED',
        });
      }
    }
  });

  it('awards only the first pass', () => {
    expect(decideAcademyResult(none, true)).toEqual({ ok: true, result: 'PASS', changed: true, award: true });
    expect(decideAcademyResult({ ...none, result: 'FAIL' }, true)).toEqual({
      ok: true,
      result: 'PASS',
      changed: true,
      award: true,
    });
    expect(decideAcademyResult({ ...none, result: 'PASS' }, true)).toEqual({
      ok: true,
      result: 'PASS',
      changed: false,
      award: false,
    });
  });

  it('records a fail without points, and a repeated fail changes nothing', () => {
    expect(decideAcademyResult(none, false)).toEqual({
      ok: true,
      result: 'FAIL',
      changed: true,
      award: false,
    });
    expect(decideAcademyResult({ ...none, result: 'FAIL' }, false)).toEqual({
      ok: true,
      result: 'FAIL',
      changed: false,
      award: false,
    });
  });

  it('never turns a pass into a fail', () => {
    expect(decideAcademyResult({ ...none, result: 'PASS' }, false)).toEqual({
      ok: false,
      reason: 'RESULT_FINAL',
    });
  });
});

describe('nextNote', () => {
  it('keeps, replaces or clears the stored note', () => {
    expect(nextNote('cũ', undefined)).toBe('cũ');
    expect(nextNote('cũ', 'mới')).toBe('mới');
    expect(nextNote('cũ', '')).toBeNull();
    expect(nextNote(null, undefined)).toBeNull();
  });
});
