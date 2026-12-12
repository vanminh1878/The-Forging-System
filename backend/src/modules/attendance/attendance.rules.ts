/** Pure rules of the coach's attendance review (ATT-03, ATT-04). */

export type AttendanceStatus = 'UPCOMING' | 'AWAITING_COACH' | 'CONFIRMED_PASS' | 'CONFIRMED_FAIL' | 'ABSENT';

export type ReviewedStatus = 'CONFIRMED_PASS' | 'CONFIRMED_FAIL' | 'ABSENT';

/** What happens to the package session taken at check-in. */
export type SessionCharge = 'REFUND' | 'RECHARGE' | null;

export type ReviewRefusal = 'ALREADY_PASSED' | 'NOT_CHECKED_IN';

export interface AttendanceState {
  status: AttendanceStatus;
  checkedIn: boolean;
  /** True when check-in took a session off a package (attendances.membership_id). */
  hasMembership: boolean;
}

export type ReviewVerdict = { present: false } | { present: true; completionPercent: number };

export type ReviewDecision =
  { ok: true; status: ReviewedStatus; charge: SessionCharge } | { ok: false; reason: ReviewRefusal };

/**
 * "Present" needs a check-in; "absent" is allowed for anyone not yet passed. A passed session is final.
 * An absent learner who had checked in gets the session back, and pays it again when marked present later.
 */
export function decideReview(
  current: AttendanceState,
  verdict: ReviewVerdict,
  threshold: number,
): ReviewDecision {
  if (current.status === 'CONFIRMED_PASS') return { ok: false, reason: 'ALREADY_PASSED' };
  const charged = current.checkedIn && current.hasMembership;
  const wasAbsent = current.status === 'ABSENT';
  if (!verdict.present)
    return { ok: true, status: 'ABSENT', charge: charged && !wasAbsent ? 'REFUND' : null };
  if (!current.checkedIn) return { ok: false, reason: 'NOT_CHECKED_IN' };
  return {
    ok: true,
    status: verdict.completionPercent >= threshold ? 'CONFIRMED_PASS' : 'CONFIRMED_FAIL',
    charge: charged && wasAbsent ? 'RECHARGE' : null,
  };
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

/** On time = checked in no later than the start plus the grace minutes (server time on both sides). */
export function isOnTime(checkinAt: Date, startsAt: Date, graceMinutes: number): boolean {
  return checkinAt.getTime() <= startsAt.getTime() + graceMinutes * 60_000;
}

/** Academy and exam sessions earn their points from the recorded result, not from the confirmation. */
export function isAcademySession(sessionType: string, isExam: boolean): boolean {
  return isExam || sessionType === 'ACADEMY';
}

export type AcademyResult = 'PASS' | 'FAIL';

export type AcademyRefusal = 'NOT_CONFIRMED' | 'RESULT_FINAL';

export type AcademyDecision =
  | {
      ok: true;
      result: AcademyResult;
      /** False when the stored result is repeated: nothing to announce or post. */
      changed: boolean;
      /** True when this call may post the Academy points (first PASS only). */
      award: boolean;
    }
  | { ok: false; reason: AcademyRefusal };

/**
 * ATD-03: the result of an Academy / exam session needs the learner's confirmed pass first. A PASS is
 * final (points are posted once, an admin corrects them); a FAIL may still become a PASS (retake).
 */
export function decideAcademyResult(
  current: { status: AttendanceStatus; result: AcademyResult | null },
  passed: boolean,
): AcademyDecision {
  if (current.status !== 'CONFIRMED_PASS') return { ok: false, reason: 'NOT_CONFIRMED' };
  const result: AcademyResult = passed ? 'PASS' : 'FAIL';
  if (current.result === 'PASS') {
    return passed
      ? { ok: true, result, changed: false, award: false }
      : { ok: false, reason: 'RESULT_FINAL' };
  }
  return { ok: true, result, changed: current.result !== result, award: passed };
}

export interface SessionDpInput {
  /** The session type's maximum, or the session's own override. */
  maxDp: number;
  onTime: boolean;
  onTimeDp: number;
  drillDp: number;
  /** Granted separately, but part of the session maximum. */
  attitudeDp: number;
}

/**
 * DP V2: completion + on time + drills (always met by a pass) make the session award; attitude is the
 * fourth part. Completion is what is left of the maximum after the three add-ons (Group: 60 - 20 = 40).
 */
export function sessionDp(i: SessionDpInput): number {
  const completion = Math.max(0, i.maxDp - i.onTimeDp - i.drillDp - i.attitudeDp);
  return completion + (i.onTime ? i.onTimeDp : 0) + i.drillDp;
}
