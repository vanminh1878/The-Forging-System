import { daysBetween } from '../../common/utils/time';

/** Pure rules of the comeback bonus (CMB-01, CMB-02). */

/** Whole local calendar days between the previous passed session and the one just confirmed. */
export function gapDays(previousDate: string, currentDate: string): number {
  return daysBetween(previousDate, currentDate);
}

/** An absence of at least `thresholdDays` days (inclusive: 14 days away counts, 13 does not). */
export function isComeback(gap: number, thresholdDays: number): boolean {
  return gap >= thresholdDays;
}

/**
 * One bonus per absence: the key is the last session before the absence, so however many times the
 * return is confirmed again (retry, late confirmation of an older session) it pays once.
 */
export function comebackKey(previousAttendanceId: string): string {
  return `comeback:${previousAttendanceId}`;
}
