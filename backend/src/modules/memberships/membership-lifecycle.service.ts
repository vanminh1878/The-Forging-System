import { DomainEvents, eventBus } from '../../common/events/event-bus';
import { clock } from '../../common/utils/clock';
import { logger } from '../../common/utils/logger';
import { addDays, addMonthsToDate, localDate, startOfLocalDay } from '../../common/utils/time';
import { env } from '../../config/env';
import { db } from '../../db/database';
import type { MembershipEvent } from '../../shared/events';
import type { AuditService } from '../audit/audit.service';
import type { MemberService } from '../members/member.service';
import { INACTIVE_ACCOUNT_MESSAGE } from '../members/member.types';
import { NotificationEvent } from '../notifications/notification.events';
import type { NotifierPort } from '../notifications/notification.service';
import type { SettingsService } from '../settings/settings.service';
import type {
  LifecycleMemberRow,
  MembershipLifecycleRepository,
  OpenPackageRow,
  QuietMemberRow,
} from './membership-lifecycle.repository';
import type { MembershipRepository } from './membership.repository';
import {
  endingOf,
  formatDmy,
  inactivityOf,
  isEndingSoon,
  isValid,
  latestDate,
  periodFrom,
  usageOf,
} from './membership.rules';
import type { MembershipUsage, PackageEnding } from './membership.rules';

/** Names listed in a staff summary before it switches to "và N người khác". */
const NAMES_IN_SUMMARY = 5;

interface ExpiryOutcome {
  line: string;
  frozen: boolean;
}

/**
 * Scheduled jobs of the package lifecycle. Every `run*` method is idempotent, runs inside the
 * job's tenant transaction and isolates each member in a savepoint.
 */
export class MembershipLifecycleService {
  constructor(
    private readonly repo: MembershipLifecycleRepository,
    private readonly memberships: MembershipRepository,
    private readonly notifier: NotifierPort,
    private readonly audit: AuditService,
    private readonly members: MemberService,
    private readonly settings: SettingsService,
  ) {}

  /**
   * MJOB-01: closes the packages that are over, starts the queued one, and freezes the account when
   * nothing is left. A used-up package stays open while one of its sessions waits for the coach.
   */
  async runExpiry(now: Date = clock.now()): Promise<string[]> {
    const today = localDate(now);
    const lines: string[] = [];
    const frozen: string[] = [];
    for (const memberId of await this.repo.expiryCandidates(today)) {
      await this.isolated(memberId, lines, async () => {
        const member = await this.repo.lockMember(memberId);
        if (!member) return;
        const outcome = await this.expireMember(memberId, member, today, now);
        if (!outcome) return;
        lines.push(outcome.line);
        if (outcome.frozen) frozen.push(member.fullName);
      });
    }
    if (frozen.length > 0)
      await this.notifier.notifyStaff(
        'RECEPTIONIST',
        NotificationEvent.MEMBERSHIP_EXPIRE,
        'Gói tập hết hạn',
        `${frozen.length} học viên vừa bị đóng băng vì hết gói: ${listNames(frozen)}. Cần tư vấn gia hạn.`,
      );
    return lines.length > 0 ? lines : ['Không có gói tập nào cần xử lý.'];
  }

  /**
   * MJOB-03: turns learners INACTIVE after `membership.inactive_months` without a package or any
   * activity, and warns them `membership.inactive_warn_days` days before.
   */
  async runInactivity(now: Date = clock.now()): Promise<string[]> {
    const today = localDate(now);
    const months = await this.settings.getNumber('membership.inactive_months');
    const warnDays = await this.settings.getNumber('membership.inactive_warn_days');
    // A rough cut for the query (a few days wide because months differ in length).
    const quietSince = startOfLocalDay(addDays(addMonthsToDate(today, -months), warnDays + 4));
    const lines: string[] = [];
    const turned: string[] = [];
    for (const m of await this.repo.quietMembers(quietSince, env.APP_TIMEZONE)) {
      const { step, deadline, daysLeft } = inactivityOf({ anchor: anchorOf(m), today, months, warnDays });
      if (step === 'WAIT') continue;
      await this.isolated(m.id, lines, async () => {
        if (step === 'WARN') {
          if (await this.warnInactivity(m.id, deadline, daysLeft))
            lines.push(`${m.fullName}: cảnh báo, còn ${daysLeft} ngày.`);
        } else if (await this.inactivate(m.id, months, deadline)) {
          lines.push(`${m.fullName}: chuyển sang không hoạt động.`);
          turned.push(m.fullName);
        }
      });
    }
    if (turned.length > 0)
      await this.notifier.notifyStaff(
        'ADMIN',
        NotificationEvent.ACCOUNT_INACTIVE,
        'Học viên chuyển Inactive',
        `${turned.length} học viên vừa chuyển sang không hoạt động: ${listNames(turned)}.`,
      );
    return lines.length > 0 ? lines : ['Không có tài khoản nào cần xử lý.'];
  }

  /** False when this deadline was already announced. */
  private warnInactivity(memberId: string, deadline: string, daysLeft: number): Promise<boolean> {
    return this.notifier.notifyMember({
      userId: memberId,
      event: NotificationEvent.INACTIVE_WARNING,
      title: 'ĐÃ LÂU BẠN CHƯA QUAY LẠI',
      body:
        `Tài khoản sẽ chuyển sang không hoạt động sau ${daysLeft} ngày nữa (${formatDmy(deadline)}). ` +
        'DP, hạng và HVP Marks của bạn vẫn được lưu.',
      dedupeKey: `inactive-warning:${memberId}:${deadline}`,
    });
  }

  /** False when the member changed since the query (a package was activated, or already inactive). */
  private async inactivate(memberId: string, months: number, deadline: string): Promise<boolean> {
    const member = await this.repo.lockMember(memberId);
    if (!member || member.status === 'INACTIVE') return false;
    if ((await this.repo.activePackage(memberId)) || (await this.repo.scheduledPackage(memberId)))
      return false;
    await this.members.changeStatus({
      memberId,
      status: 'INACTIVE',
      reason: `Không hoạt động quá ${months} tháng (hệ thống tự động)`,
      by: null,
      via: 'BATCH',
      notifyMember: false,
    });
    await this.notifier.notifyMember({
      userId: memberId,
      event: NotificationEvent.ACCOUNT_INACTIVE,
      title: 'TÀI KHOẢN KHÔNG HOẠT ĐỘNG',
      body: INACTIVE_ACCOUNT_MESSAGE,
      dedupeKey: `inactive:${memberId}:${deadline}`,
    });
    return true;
  }

  /**
   * MJOB-04: reminds learners once per package when it is about to end (days or sessions left at
   * the `membership.remind_*` thresholds). The copy is the tenant's MEMBERSHIP_EXPIRE template.
   */
  async runReminder(now: Date = clock.now()): Promise<string[]> {
    const today = localDate(now);
    const remindDays = await this.settings.getNumber('membership.remind_days');
    const remindSessions = await this.settings.getNumber('membership.remind_sessions');
    const lines: string[] = [];
    for (const row of await this.repo.reminderCandidates()) {
      const usage = usageOf(row, today);
      if (!isValid(usage) || !isEndingSoon(usage, remindDays, remindSessions)) continue;
      await this.isolated(row.memberId, lines, async () => {
        const sent = await this.notifier.notifyFromTemplate(
          row.memberId,
          NotificationEvent.MEMBERSHIP_EXPIRE,
          {
            rank: row.rankName ?? 'Hạng của bạn',
            days: usage.daysRemaining ?? '',
            sessions: usage.sessionsRemaining ?? '',
          },
          {
            dedupeKey: `membership-reminder:${row.membershipId}`,
            payload: { membershipId: row.membershipId },
          },
        );
        if (sent) lines.push(`${row.fullName}: đã nhắc gia hạn (${remainingText(usage)}).`);
      });
    }
    return lines.length > 0 ? lines : ['Không có học viên nào cần nhắc.'];
  }

  /** Runs with the member row locked. Null when nothing changed. */
  private async expireMember(
    memberId: string,
    member: LifecycleMemberRow,
    today: string,
    now: Date,
  ): Promise<ExpiryOutcome | null> {
    const current = await this.repo.activePackage(memberId);
    let closed: string | null = null;
    if (current) {
      const ending = endingOf(current, today);
      if (!ending) return null;
      await this.closePackage(memberId, current, ending, now);
      closed = `${member.fullName}: ${current.packageName} ${ENDING_LABEL[ending]}`;
    }

    const last = await this.repo.lastEndedPackage(memberId, today);
    if (last?.awaitingCoach) return null;

    const next = await this.repo.scheduledPackage(memberId);
    if (next) {
      const period = periodFrom(next, today);
      await this.repo.activateScheduled({ id: next.id, ...period, now });
      await this.audit.record({
        actorId: null,
        action: 'MEMBERSHIP_ACTIVATED',
        entityType: 'MEMBERSHIP',
        entityId: next.id,
        before: { status: 'SCHEDULED', startDate: next.startDate, endDate: next.endDate },
        after: { status: 'ACTIVE', ...period },
        reason: 'Gói trước đã kết thúc, kích hoạt gói nối tiếp',
      });
      await eventBus.emit(DomainEvents.MEMBERSHIP_ACTIVATED, {
        membershipId: next.id,
        memberId,
        packageTypeId: next.packageTypeId,
      } satisfies MembershipEvent);
      const until = period.endDate ? `, dùng đến hết ngày ${formatDmy(period.endDate)}` : '';
      await this.notifier.notifyMember({
        userId: memberId,
        event: NotificationEvent.RENEWAL_COMPLETED,
        title: 'GÓI NỐI TIẾP ĐÃ KÍCH HOẠT',
        body: `Gói ${next.packageName} đã được kích hoạt từ hôm nay${until}.`,
        payload: { membershipId: next.id },
        dedupeKey: `membership-activated:${next.id}`,
      });
      return {
        line: `${closed ?? member.fullName} → kích hoạt gói nối tiếp ${next.packageName}.`,
        frozen: false,
      };
    }

    // A package that closed before the last status change was already dealt with (or overruled by staff).
    const unhandled = !!last && (!member.statusSince || last.endedAt > member.statusSince);
    if (member.status !== 'ACTIVE' || !unhandled)
      return closed ? { line: `${closed}.`, frozen: false } : null;

    const why = `Gói ${last.packageName} ${ENDING_LABEL[last.status]}`;
    await this.members.changeStatus({
      memberId,
      status: 'FROZEN',
      reason: `${why} (hệ thống tự động)`,
      by: null,
      via: 'BATCH',
      notifyMember: false,
    });
    await this.notifier.notifyMember({
      userId: memberId,
      event: NotificationEvent.MEMBERSHIP_EXPIRE,
      title: 'GÓI TẬP ĐÃ KẾT THÚC',
      body:
        `${why}. Tài khoản chuyển sang Đóng băng: bạn vẫn xem được hồ sơ và đổi quà bằng Marks, ` +
        'nhưng chưa check-in được cho tới khi gia hạn.',
      payload: { membershipId: last.id },
      dedupeKey: `membership-ended:${last.id}`,
    });
    return { line: `${closed ?? `${member.fullName}: ${why}`} → đóng băng tài khoản.`, frozen: true };
  }

  private async closePackage(
    memberId: string,
    pkg: OpenPackageRow,
    ending: PackageEnding,
    now: Date,
  ): Promise<void> {
    if (ending === 'EXPIRED') await this.memberships.expireMembership(pkg.id, now);
    else await this.repo.completePackage(pkg.id, now);
    await this.audit.record({
      actorId: null,
      action: `MEMBERSHIP_${ending}`,
      entityType: 'MEMBERSHIP',
      entityId: pkg.id,
      before: { status: 'ACTIVE' },
      after: { status: ending },
      reason: `Gói ${ENDING_LABEL[ending]} (hệ thống tự động)`,
    });
    const event = ending === 'EXPIRED' ? DomainEvents.MEMBERSHIP_EXPIRED : DomainEvents.MEMBERSHIP_COMPLETED;
    await eventBus.emit(event, {
      membershipId: pkg.id,
      memberId,
      packageTypeId: pkg.packageTypeId,
    } satisfies MembershipEvent);
  }

  /** One member's failure rolls back only that member and is reported in the run's lines. */
  private async isolated(memberId: string, lines: string[], work: () => Promise<void>): Promise<void> {
    try {
      await db.nested(work);
    } catch (err) {
      logger.error({ err, memberId }, 'membership lifecycle job failed for one member');
      lines.push(`Lỗi với học viên ${memberId}: ${err instanceof Error ? err.message : String(err)}`);
    }
  }
}

const ENDING_LABEL: Record<PackageEnding, string> = {
  EXPIRED: 'đã hết hạn',
  COMPLETED: 'đã dùng hết buổi',
};

/** The 12 months count from the latest sign that the member was around. */
function anchorOf(m: QuietMemberRow): string {
  return latestDate(
    localDate(m.joinedAt),
    m.lastActivityAt && localDate(m.lastActivityAt),
    m.reopenedAt && localDate(m.reopenedAt),
    m.lastPackageEnd,
  );
}

function remainingText(u: MembershipUsage): string {
  const parts: string[] = [];
  if (u.daysRemaining !== null) parts.push(`còn ${u.daysRemaining} ngày`);
  if (u.sessionsRemaining !== null) parts.push(`còn ${u.sessionsRemaining} buổi`);
  return parts.join(', ');
}

function listNames(names: string[]): string {
  const rest = names.length - NAMES_IN_SUMMARY;
  const shown = names.slice(0, NAMES_IN_SUMMARY).join(', ');
  return rest > 0 ? `${shown} và ${rest} người khác` : shown;
}
