import { AppError, conflict, notFound, unprocessable } from '../../common/errors/app-error';
import { clock } from '../../common/utils/clock';
import { env } from '../../config/env';
import type { MembershipPort } from '../../shared/ports';
import type { AuditService } from '../audit/audit.service';
import { NotificationEvent } from '../notifications/notification.events';
import type { NotifierPort } from '../notifications/notification.service';
import type { AttendanceRepository, ReviewRow, ReviewSessionRow } from './attendance.repository';
import { decidePresence, hasStarted, nextNote } from './attendance.rules';
import type { ReviewRefusal, SessionCharge } from './attendance.rules';

export interface ReviewInput {
  present: boolean;
  note?: string;
}

export interface ReviewResult {
  attendanceId: string;
  sessionId: string;
  memberId: string;
  status: string;
  checkinAt: Date | null;
  completionPercent: number | null;
  dpAwarded: number;
  marksAwarded: number;
  coachNote: string | null;
  /** True when this call gave the package session taken at check-in back to the learner. */
  sessionRefunded: boolean;
}

const refusal = (reason: ReviewRefusal): AppError =>
  reason === 'ALREADY_PASSED'
    ? conflict(
        'Buổi này đã được xác nhận Đạt nên không chấm lại được. Liên hệ quản trị viên nếu cần điều chỉnh điểm.',
        'ATTENDANCE_ALREADY_PASSED',
      )
    : unprocessable(
        'Học viên chưa check-in nên chỉ chấm được Vắng. Nhờ lễ tân check-in hộ nếu học viên có mặt.',
        'ATTENDANCE_NOT_CHECKED_IN',
      );

/** ATT-03: the coach of a session records who was there. */
export class AttendanceService {
  constructor(
    private readonly repo: AttendanceRepository,
    private readonly memberships: MembershipPort,
    private readonly notifier: NotifierPort,
    private readonly audit: AuditService,
  ) {}

  async review(
    coachId: string,
    sessionId: string,
    memberId: string,
    input: ReviewInput,
  ): Promise<ReviewResult> {
    const session = await this.reviewableSession(coachId, sessionId);
    if (!(await this.repo.onRoster(sessionId, memberId, env.APP_TIMEZONE))) {
      throw new AppError(404, 'MEMBER_NOT_IN_SESSION', 'Học viên không thuộc buổi tập này.');
    }
    await this.repo.ensureRow(sessionId, memberId);
    const before = (await this.repo.lock(sessionId, memberId)) as ReviewRow;

    const decision = decidePresence(
      {
        status: before.attendanceStatus,
        checkedIn: before.checkinAt !== null,
        hasMembership: before.membershipId !== null,
      },
      input.present,
    );
    if (!decision.ok) throw refusal(decision.reason);

    const note = nextNote(before.coachNote, input.note);
    // A retry that changes nothing writes nothing.
    if (decision.status === before.attendanceStatus && note === before.coachNote) {
      return this.result(sessionId, memberId, before, false);
    }

    await this.settleSession(before.membershipId, decision.charge);
    const absent = decision.status === 'ABSENT';
    const after = (await this.repo.save(before.id, {
      status: decision.status,
      note,
      reviewedBy: absent ? coachId : null,
      reviewedAt: absent ? clock.now() : null,
    })) as ReviewRow;
    await this.audit.record({
      actorId: coachId,
      action: 'ATTENDANCE_REVIEWED',
      entityType: 'ATTENDANCE',
      entityId: after.id,
      before: { status: before.attendanceStatus, coachNote: before.coachNote },
      after: { status: after.attendanceStatus, coachNote: after.coachNote, sessionCharge: decision.charge },
      reason: note ?? (absent ? 'Coach xác nhận học viên vắng mặt' : 'Coach xác nhận học viên có mặt'),
    });
    if (absent && before.attendanceStatus !== 'ABSENT') await this.tellAbsent(memberId, session, after.id);
    return this.result(sessionId, memberId, after, decision.charge === 'REFUND');
  }

  /** The coach's own session that has started and was not cancelled. */
  private async reviewableSession(coachId: string, sessionId: string): Promise<ReviewSessionRow> {
    const session = await this.repo.ownSession(coachId, sessionId);
    if (!session) throw notFound('Buổi tập');
    if (session.status === 'CANCELLED') {
      throw unprocessable('Buổi tập đã bị huỷ nên không chấm được.', 'SESSION_CANCELLED');
    }
    if (!hasStarted(session.startsAt, clock.now())) {
      throw unprocessable('Chỉ chấm được từ giờ bắt đầu buổi tập.', 'SESSION_NOT_STARTED');
    }
    return session;
  }

  private async settleSession(membershipId: string | null, charge: SessionCharge): Promise<void> {
    if (!membershipId || !charge) return;
    if (charge === 'REFUND') return this.memberships.restoreSession(membershipId);
    try {
      await this.memberships.consumeSession(membershipId);
    } catch (err) {
      if (!(err instanceof AppError && err.code === 'MEMBERSHIP_NOT_USABLE')) throw err;
      throw unprocessable(
        'Không trừ lại được lượt tập: gói của học viên đã hết hạn hoặc hết số buổi.',
        'MEMBERSHIP_NOT_USABLE',
      );
    }
  }

  private async tellAbsent(memberId: string, session: ReviewSessionRow, attendanceId: string): Promise<void> {
    await this.notifier.notifyMember({
      userId: memberId,
      event: NotificationEvent.ABSENT,
      title: 'VẮNG MẶT',
      body: `Bạn vắng mặt ở ${session.title ?? 'buổi tập'}. Không phát sinh DP/Marks cho buổi này.`,
      payload: { sessionId: session.id, attendanceId },
      dedupeKey: `attendance-absent:${attendanceId}`,
    });
  }

  private result(sessionId: string, memberId: string, row: ReviewRow, refunded: boolean): ReviewResult {
    return {
      attendanceId: row.id,
      sessionId,
      memberId,
      status: row.attendanceStatus,
      checkinAt: row.checkinAt,
      completionPercent: row.completionPercent,
      dpAwarded: row.dpAwarded,
      marksAwarded: row.marksAwarded,
      coachNote: row.coachNote,
      sessionRefunded: refunded,
    };
  }
}
