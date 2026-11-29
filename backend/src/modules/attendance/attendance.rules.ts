/** Pure rules of the coach's attendance review (ATT-03). */

export type AttendanceStatus = 'UPCOMING' | 'AWAITING_COACH' | 'CONFIRMED_PASS' | 'CONFIRMED_FAIL' | 'ABSENT';

/** What happens to the package session taken at check-in. */
export type SessionCharge = 'REFUND' | 'RECHARGE' | null;

export type ReviewRefusal = 'ALREADY_PASSED' | 'NOT_CHECKED_IN';

export interface AttendanceState {
  status: AttendanceStatus;
  checkedIn: boolean;
  /** True when check-in took a session off a package (attendances.membership_id). */
  hasMembership: boolean;
}

export type PresenceDecision =
  | { ok: true; status: 'ABSENT' | 'AWAITING_COACH'; charge: SessionCharge }
  | { ok: false; reason: ReviewRefusal };

/**
 * "Present" needs a check-in; "absent" is allowed for anyone not yet passed. A passed session is final.
 * An absent learner who had checked in gets the session back, and pays it again when marked present later.
 */
export function decidePresence(current: AttendanceState, present: boolean): PresenceDecision {
  if (current.status === 'CONFIRMED_PASS') return { ok: false, reason: 'ALREADY_PASSED' };
  const charged = current.checkedIn && current.hasMembership;
  const wasAbsent = current.status === 'ABSENT';
  if (!present) return { ok: true, status: 'ABSENT', charge: charged && !wasAbsent ? 'REFUND' : null };
  if (!current.checkedIn) return { ok: false, reason: 'NOT_CHECKED_IN' };
  return { ok: true, status: 'AWAITING_COACH', charge: charged && wasAbsent ? 'RECHARGE' : null };
}

/** The coach may review from the moment the session starts. */
export function hasStarted(startsAt: Date, now: Date): boolean {
  return now.getTime() >= startsAt.getTime();
}

/** `undefined` keeps the stored note, an empty one clears it. */
export function nextNote(stored: string | null, input: string | undefined): string | null {
  if (input === undefined) return stored;
  return input === '' ? null : input;
}
