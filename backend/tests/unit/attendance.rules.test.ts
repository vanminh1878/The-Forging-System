import { describe, expect, it } from 'vitest';
import { decidePresence, hasStarted, nextNote } from '../../src/modules/attendance/attendance.rules';
import type { AttendanceState } from '../../src/modules/attendance/attendance.rules';

const state = (
  status: AttendanceState['status'],
  checkedIn: boolean,
  hasMembership = checkedIn,
): AttendanceState => ({
  status,
  checkedIn,
  hasMembership,
});

describe('decidePresence (ATT-03)', () => {
  it.each([
    // status, checked in, present, next status, charge
    ['UPCOMING', false, false, 'ABSENT', null],
    ['AWAITING_COACH', true, false, 'ABSENT', 'REFUND'],
    ['CONFIRMED_FAIL', true, false, 'ABSENT', 'REFUND'],
    ['ABSENT', true, false, 'ABSENT', null],
    ['ABSENT', false, false, 'ABSENT', null],
    ['AWAITING_COACH', true, true, 'AWAITING_COACH', null],
    ['CONFIRMED_FAIL', true, true, 'AWAITING_COACH', null],
    ['ABSENT', true, true, 'AWAITING_COACH', 'RECHARGE'],
  ] as const)('%s (checked in: %s), present: %s -> %s, %s', (status, checkedIn, present, next, charge) => {
    expect(decidePresence(state(status, checkedIn), present)).toEqual({ ok: true, status: next, charge });
  });

  it('never moves money for a check-in without a package', () => {
    expect(decidePresence(state('AWAITING_COACH', true, false), false)).toMatchObject({ charge: null });
    expect(decidePresence(state('ABSENT', true, false), true)).toMatchObject({ charge: null });
  });

  it.each([true, false])('a passed session is final (present: %s)', (present) => {
    expect(decidePresence(state('CONFIRMED_PASS', true), present)).toEqual({
      ok: false,
      reason: 'ALREADY_PASSED',
    });
  });

  it.each(['UPCOMING', 'ABSENT'] as const)('%s without a check-in cannot be marked present', (status) => {
    expect(decidePresence(state(status, false), true)).toEqual({ ok: false, reason: 'NOT_CHECKED_IN' });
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

describe('nextNote', () => {
  it('keeps, replaces or clears the stored note', () => {
    expect(nextNote('cũ', undefined)).toBe('cũ');
    expect(nextNote('cũ', 'mới')).toBe('mới');
    expect(nextNote('cũ', '')).toBeNull();
    expect(nextNote(null, undefined)).toBeNull();
  });
});
