import { addDays, addMonthsToDate, daysBetween } from '../../common/utils/time';

export type RenewNotice = 'NO_PACKAGE' | 'ENDED' | 'ENDING_SOON' | 'OK';

export interface MembershipUsage {
  /** null = unlimited sessions. */
  sessionsRemaining: number | null;
  /** Calendar days left in the tenant timezone (0 = last day); null = no end date. */
  daysRemaining: number | null;
}

export function usageOf(
  m: { totalSessions: number | null; usedSessions: number; endDate: string | null },
  today: string,
): MembershipUsage {
  return {
    sessionsRemaining: m.totalSessions === null ? null : Math.max(0, m.totalSessions - m.usedSessions),
    daysRemaining: m.endDate === null ? null : daysBetween(today, m.endDate),
  };
}

/** An ACTIVE row can still be stale until the expiry job runs: it is valid only with days and sessions left. */
export function isValid(u: MembershipUsage): boolean {
  return (
    (u.daysRemaining === null || u.daysRemaining >= 0) &&
    (u.sessionsRemaining === null || u.sessionsRemaining > 0)
  );
}

/** Whether an ACTIVE package can be charged for a session on `onDate` (YYYY-MM-DD, compared as strings). */
export function isUsableOn(
  m: { startDate: string; endDate: string | null; totalSessions: number | null; usedSessions: number },
  onDate: string,
): boolean {
  return (
    m.startDate <= onDate &&
    (m.endDate === null || m.endDate >= onDate) &&
    (m.totalSessions === null || m.usedSessions < m.totalSessions)
  );
}

export function isEndingSoon(u: MembershipUsage, remindDays: number, remindSessions: number): boolean {
  return (
    (u.daysRemaining !== null && u.daysRemaining <= remindDays) ||
    (u.sessionsRemaining !== null && u.sessionsRemaining <= remindSessions)
  );
}

export type PackageEnding = 'EXPIRED' | 'COMPLETED';

/**
 * How an ACTIVE package ends on `today`, or null while it stays open. A used-up package waits until
 * the coach has graded every charged session, because an absence gives the session back.
 */
export function endingOf(
  m: {
    endDate: string | null;
    totalSessions: number | null;
    usedSessions: number;
    expireOnZero: boolean;
    awaitingCoach: boolean;
  },
  today: string,
): PackageEnding | null {
  if (m.endDate !== null && m.endDate < today) return 'EXPIRED';
  const usedUp = m.totalSessions !== null && m.usedSessions >= m.totalSessions;
  return usedUp && m.expireOnZero && !m.awaitingCoach ? 'COMPLETED' : null;
}

/** A queued package starts today and keeps its length, so an early or late switch loses no days. */
export function periodFrom(
  planned: { startDate: string; endDate: string | null },
  today: string,
): { startDate: string; endDate: string | null } {
  const length = planned.endDate === null ? null : daysBetween(planned.startDate, planned.endDate);
  return { startDate: today, endDate: length === null ? null : addDays(today, length) };
}

/** The latest of the dates (YYYY-MM-DD) that show a member was still around. */
export function latestDate(first: string, ...others: (string | null)[]): string {
  return others.reduce<string>((latest, d) => (d !== null && d > latest ? d : latest), first);
}

export type InactivityStep = 'INACTIVATE' | 'WARN' | 'WAIT';

/**
 * What to do `months` calendar months after `anchor`: the account turns inactive on the deadline
 * and is warned during the `warnDays` days before it (0 = no warning).
 */
export function inactivityOf(input: { anchor: string; today: string; months: number; warnDays: number }): {
  step: InactivityStep;
  deadline: string;
  daysLeft: number;
} {
  const deadline = addMonthsToDate(input.anchor, input.months);
  const daysLeft = daysBetween(input.today, deadline);
  const step = daysLeft <= 0 ? 'INACTIVATE' : daysLeft <= input.warnDays ? 'WARN' : 'WAIT';
  return { step, deadline, daysLeft };
}

/** `2026-10-24` -> `24/10/2026` */
export const formatDmy = (d: string) => d.split('-').reverse().join('/');

export function renewNoticeOf(input: {
  current: MembershipUsage | null;
  hasScheduled: boolean;
  hasEnded: boolean;
  endingSoon: boolean;
}): RenewNotice {
  if (!input.current) return input.hasEnded ? 'ENDED' : 'NO_PACKAGE';
  if (!isValid(input.current)) return 'ENDED';
  // A queued follow-on package means the member already renewed.
  return input.endingSoon && !input.hasScheduled ? 'ENDING_SOON' : 'OK';
}
