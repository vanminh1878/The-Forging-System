import { DomainEvents, eventBus } from '../../common/events/event-bus';
import { clock } from '../../common/utils/clock';
import { logger } from '../../common/utils/logger';
import { localDate } from '../../common/utils/time';
import { db } from '../../db/database';
import type { MembershipEvent } from '../../shared/events';
import type { AuditService } from '../audit/audit.service';
import type { MemberService } from '../members/member.service';
import { NotificationEvent } from '../notifications/notification.events';
import type { NotifierPort } from '../notifications/notification.service';
import type {
  LifecycleMemberRow,
  MembershipLifecycleRepository,
  OpenPackageRow,
} from './membership-lifecycle.repository';
import type { MembershipRepository } from './membership.repository';
import { endingOf, formatDmy, periodFrom } from './membership.rules';
import type { PackageEnding } from './membership.rules';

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

function listNames(names: string[]): string {
  const rest = names.length - NAMES_IN_SUMMARY;
  const shown = names.slice(0, NAMES_IN_SUMMARY).join(', ');
  return rest > 0 ? `${shown} và ${rest} người khác` : shown;
}
