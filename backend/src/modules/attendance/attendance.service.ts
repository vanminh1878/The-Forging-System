import { AppError, conflict, notFound, unprocessable } from '../../common/errors/app-error';
import { DomainEvents, eventBus } from '../../common/events/event-bus';
import { clock } from '../../common/utils/clock';
import { localDate, monthStartOf, startOfLocalDay } from '../../common/utils/time';
import { env } from '../../config/env';
import { db } from '../../db/database';
import type { AttendanceConfirmedEvent } from '../../shared/events';
import type { MembershipPort } from '../../shared/ports';
import type { AuditService } from '../audit/audit.service';
import { NotificationEvent } from '../notifications/notification.events';
import type { NotifierPort } from '../notifications/notification.service';
import type { AwardInput, PointsPort } from '../points/points.service';
import type { SettingsService } from '../settings/settings.service';
import type { AttendanceRepository, ReviewRow, ReviewSessionRow } from './attendance.repository';
import {
  decideReview,
  hasStarted,
  isAcademySession,
  isOnTime,
  nextNote,
  sessionDp,
} from './attendance.rules';
import type { ReviewRefusal, ReviewVerdict, SessionCharge } from './attendance.rules';
import type { BulkReviewInput, ReviewInput } from './attendance.validation';

export type ReviewWarningCode =
  | 'DAILY_LIMIT_REACHED'
  | 'ACADEMY_POINTS_PENDING'
  | 'ATTITUDE_REQUIRES_PASS'
  | 'COACH_ATTITUDE_LIMIT'
  | 'ATTITUDE_NOT_GRANTED';

/** The review was saved, but something the coach may expect did not happen. */
export interface ReviewWarning {
  code: ReviewWarningCode;
  message: string;
}

const WARNINGS: Record<ReviewWarningCode, string> = {
  DAILY_LIMIT_REACHED: 'Học viên đã có 1 buổi được tính trong ngày này nên buổi này không cộng DP/Marks.',
  ACADEMY_POINTS_PENDING: 'Buổi Academy/kiểm tra: điểm buổi được cộng khi có kết quả kiểm tra.',
  ATTITUDE_REQUIRES_PASS: 'Chỉ trao điểm thái độ cho buổi được xác nhận Đạt.',
  COACH_ATTITUDE_LIMIT: 'Bạn đã hết lượt trao điểm thái độ. Liên hệ quản trị viên nếu cần thêm.',
  ATTITUDE_NOT_GRANTED: 'Buổi này đã được xác nhận trước đó nên không trao thêm điểm thái độ.',
};
const warning = (code: ReviewWarningCode): ReviewWarning => ({ code, message: WARNINGS[code] });

export interface ReviewResult {
  attendanceId: string;
  sessionId: string;
  memberId: string;
  status: string;
  checkinAt: Date | null;
  completionPercent: number | null;
  /** Posted to the ledger for this session, attitude included (after the monthly cap). */
  dpAwarded: number;
  marksAwarded: number;
  attitudeGranted: boolean;
  coachNote: string | null;
  /** True when this call gave the package session taken at check-in back to the learner. */
  sessionRefunded: boolean;
  warnings: ReviewWarning[];
}

export type BulkReviewItem =
  | { memberId: string; outcome: 'REVIEWED'; review: ReviewResult }
  | { memberId: string; outcome: 'SKIPPED'; error: { code: string; message: string } };

export interface BulkReviewResult {
  sessionId: string;
  /** In the order the members were sent. */
  results: BulkReviewItem[];
  summary: { total: number; reviewed: number; skipped: number };
}

/** Refusals that concern one learner only: the rest of the batch goes on. Anything else aborts it. */
const SKIPPABLE = new Set([
  'MEMBER_NOT_IN_SESSION',
  'ATTENDANCE_ALREADY_PASSED',
  'ATTENDANCE_NOT_CHECKED_IN',
  'MEMBERSHIP_NOT_USABLE',
]);

/** What a passed session earns. */
interface Grade {
  /** False for a second regular pass of the day: no points, challenge or course progress. */
  counted: boolean;
  completedOn: string;
  countsDailyLimit: boolean;
  dp: number;
  marks: number;
  attitudeGranted: boolean;
  warnings: ReviewWarning[];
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

const notOnRoster = () => new AppError(404, 'MEMBER_NOT_IN_SESSION', 'Học viên không thuộc buổi tập này.');

const titleOf = (session: ReviewSessionRow): string => session.title ?? 'Buổi tập';

/** ATT-03..05: the coach of a session records who was there and how much of it they completed. */
export class AttendanceService {
  constructor(
    private readonly repo: AttendanceRepository,
    private readonly memberships: MembershipPort,
    private readonly points: PointsPort,
    private readonly settings: SettingsService,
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
    return this.reviewMember(coachId, session, memberId, input);
  }

  /**
   * ATT-08: edits the coach's note without touching the verdict or the points, so it also works on a
   * passed session. Only for a learner who checked in or was already reviewed.
   */
  async updateNote(coachId: string, sessionId: string, memberId: string, input: string) {
    await this.reviewableSession(coachId, sessionId);
    if (!(await this.repo.onRoster(sessionId, memberId, env.APP_TIMEZONE))) throw notOnRoster();
    const before = await this.repo.lock(sessionId, memberId);
    if (!before || before.attendanceStatus === 'UPCOMING') {
      throw unprocessable(
        'Chỉ ghi chú được cho học viên đã check-in hoặc đã được chấm.',
        'ATTENDANCE_NOT_REVIEWED',
      );
    }
    const note = nextNote(before.coachNote, input);
    if (note !== before.coachNote) {
      await this.repo.saveNote(before.id, note);
      await this.audit.record({
        actorId: coachId,
        action: 'ATTENDANCE_NOTE_UPDATED',
        entityType: 'ATTENDANCE',
        entityId: before.id,
        before: { coachNote: before.coachNote },
        after: { coachNote: note },
        reason: 'Coach cập nhật ghi chú buổi tập',
      });
    }
    return { attendanceId: before.id, sessionId, memberId, coachNote: note };
  }

  /**
   * The same verdict for several learners, in one transaction. A learner who cannot be reviewed is
   * rolled back to a savepoint and reported; an unexpected error rolls the whole batch back.
   */
  async reviewMany(coachId: string, sessionId: string, input: BulkReviewInput): Promise<BulkReviewResult> {
    const session = await this.reviewableSession(coachId, sessionId);
    const { memberIds, ...verdict } = input;
    if (verdict.attitude) await this.repo.lockCoachGrants(coachId);

    const done = new Map<string, BulkReviewItem>();
    // One lock order for every batch, so overlapping batches wait for each other instead of deadlocking.
    for (const memberId of [...memberIds].sort()) {
      try {
        const review = await db.nested(() => this.reviewMember(coachId, session, memberId, verdict));
        done.set(memberId, { memberId, outcome: 'REVIEWED', review });
      } catch (err) {
        if (!(err instanceof AppError && SKIPPABLE.has(err.code))) throw err;
        done.set(memberId, { memberId, outcome: 'SKIPPED', error: { code: err.code, message: err.message } });
      }
    }
    const results = memberIds.map((id) => done.get(id) as BulkReviewItem);
    const reviewed = results.filter((r) => r.outcome === 'REVIEWED').length;
    return {
      sessionId,
      results,
      summary: { total: results.length, reviewed, skipped: results.length - reviewed },
    };
  }

  private async reviewMember(
    coachId: string,
    session: ReviewSessionRow,
    memberId: string,
    input: ReviewInput,
  ): Promise<ReviewResult> {
    if (!(await this.repo.onRoster(session.id, memberId, env.APP_TIMEZONE))) throw notOnRoster();
    await this.repo.ensureRow(session.id, memberId);
    // Taken before any row lock so that two requests of the same coach cannot deadlock.
    if (input.attitude) await this.repo.lockCoachGrants(coachId);
    const before = (await this.repo.lock(session.id, memberId)) as ReviewRow;
    const note = nextNote(before.coachNote, input.note);
    const completionPercent = input.present ? (input.completionPercent as number) : null;

    if (before.attendanceStatus === 'CONFIRMED_PASS') {
      // The same confirmation sent again (lost response, double tap) answers with what was recorded.
      const repeated =
        input.present && completionPercent === before.completionPercent && note === before.coachNote;
      if (!repeated) throw refusal('ALREADY_PASSED');
      const missed = input.attitude && !before.attitudeGranted ? [warning('ATTITUDE_NOT_GRANTED')] : [];
      return this.result(session.id, memberId, before, false, missed);
    }

    const verdict: ReviewVerdict = input.present
      ? { present: true, completionPercent: completionPercent as number }
      : { present: false };
    const threshold = await this.settings.getNumber('points.completion_threshold');
    const decision = decideReview(
      {
        status: before.attendanceStatus,
        checkedIn: before.checkinAt !== null,
        hasMembership: before.membershipId !== null,
      },
      verdict,
      threshold,
    );
    if (!decision.ok) throw refusal(decision.reason);

    const passed = decision.status === 'CONFIRMED_PASS';
    const refused = input.attitude && !passed ? [warning('ATTITUDE_REQUIRES_PASS')] : [];
    // A retry that changes nothing writes nothing.
    if (
      decision.status === before.attendanceStatus &&
      completionPercent === before.completionPercent &&
      note === before.coachNote
    ) {
      return this.result(session.id, memberId, before, false, refused);
    }

    await this.settleSession(before.membershipId, decision.charge);
    const grade = passed ? await this.grade(coachId, session, memberId, before, input) : null;
    const after = (await this.repo.save(before.id, {
      status: decision.status,
      note,
      reviewedBy: coachId,
      reviewedAt: clock.now(),
      completionPercent,
      completedOn: grade?.completedOn ?? null,
      countsDailyLimit: grade?.countsDailyLimit ?? session.countsDailyLimit,
      dpAwarded: grade?.dp ?? 0,
      marksAwarded: grade?.marks ?? 0,
      attitudeGranted: grade?.attitudeGranted ?? false,
      attitudeReason: grade?.attitudeGranted ? (input.attitudeReason as string) : null,
    })) as ReviewRow;
    if (passed) await this.repo.touchCompletedSession(memberId, session.startsAt);

    await this.audit.record({
      actorId: coachId,
      action: 'ATTENDANCE_REVIEWED',
      entityType: 'ATTENDANCE',
      entityId: after.id,
      before: {
        status: before.attendanceStatus,
        completionPercent: before.completionPercent,
        coachNote: before.coachNote,
      },
      after: {
        status: after.attendanceStatus,
        completionPercent,
        coachNote: after.coachNote,
        dp: after.dpAwarded,
        marks: after.marksAwarded,
        attitudeReason: grade?.attitudeGranted ? input.attitudeReason : undefined,
        sessionCharge: decision.charge,
      },
      reason:
        note ??
        (input.present ? `Coach xác nhận hoàn thành ${completionPercent}%` : 'Coach xác nhận vắng mặt'),
    });

    if (decision.status === 'ABSENT') {
      if (before.attendanceStatus !== 'ABSENT') await this.tellAbsent(memberId, session, after.id);
    } else if (passed) {
      await this.tellCompleted(memberId, session, after);
    } else {
      await this.tellBelowThreshold(memberId, session, after.id, threshold);
    }
    // Last, so that what the listeners announce (challenge reached, new rank) follows the session itself.
    if (grade?.counted) {
      await eventBus.emit(DomainEvents.ATTENDANCE_CONFIRMED, {
        attendanceId: after.id,
        memberId,
        sessionId: session.id,
        branchId: session.branchId,
        sessionDate: grade.completedOn,
        completionPct: completionPercent as number,
        isExam: session.isExam,
        sessionType: session.sessionType,
        confirmedBy: coachId,
        membershipId: after.membershipId,
      } satisfies AttendanceConfirmedEvent);
    }
    return this.result(session.id, memberId, after, decision.charge === 'REFUND', grade?.warnings ?? refused);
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

  /**
   * Posts what a passed session earns. Only one regular pass per local day counts; Academy and exam
   * sessions wait for their result; attitude is limited per coach.
   */
  private async grade(
    coachId: string,
    session: ReviewSessionRow,
    memberId: string,
    row: ReviewRow,
    input: ReviewInput,
  ): Promise<Grade> {
    await this.repo.lockMember(memberId);
    const completedOn = localDate(session.startsAt);
    const day = await this.repo.dayPasses(memberId, completedOn, row.id);
    if (session.countsDailyLimit && day.limitUsed) {
      return {
        counted: false,
        completedOn,
        countsDailyLimit: false,
        dp: 0,
        marks: 0,
        attitudeGranted: false,
        warnings: [warning('DAILY_LIMIT_REACHED')],
      };
    }

    const grade: Grade = {
      counted: true,
      completedOn,
      countsDailyLimit: session.countsDailyLimit,
      dp: 0,
      marks: 0,
      attitudeGranted: false,
      warnings: [],
    };
    const [attitudeDp, attitudeMarks] = await Promise.all([
      this.settings.getNumber('points.attitude_dp'),
      this.settings.getNumber('points.attitude_marks'),
    ]);
    const post = async (award: Omit<AwardInput, 'memberId' | 'by' | 'attendanceId' | 'membershipId'>) => {
      if (!award.dp && !award.marks) return;
      const { transaction } = await this.points.award({
        ...award,
        memberId,
        by: coachId,
        attendanceId: row.id,
        membershipId: row.membershipId ?? undefined,
      });
      grade.dp += transaction.dpAmount;
      grade.marks += transaction.marksAmount;
    };

    if (isAcademySession(session.sessionType, session.isExam)) {
      grade.warnings.push(warning('ACADEMY_POINTS_PENDING'));
    } else {
      const [onTimeDp, drillDp, sessionMarks, defaultGrace] = await Promise.all([
        this.settings.getNumber('points.session_ontime_dp'),
        this.settings.getNumber('points.session_drill_dp'),
        this.settings.getNumber('points.session_marks'),
        this.settings.getNumber('attendance.on_time_grace_minutes'),
      ]);
      const onTime = isOnTime(row.checkinAt as Date, session.startsAt, session.graceMinutes ?? defaultGrace);
      await post({
        source: 'SESSION',
        dp: sessionDp({ maxDp: session.maxDp, onTime, onTimeDp, drillDp, attitudeDp }),
        marks: day.marksPaid ? 0 : sessionMarks,
        note: `${titleOf(session)} · hoàn thành ${input.completionPercent}%`,
        idempotencyKey: `attendance:${row.id}`,
      });
    }

    if (input.attitude) {
      if (await this.coachMayGrant(coachId)) {
        grade.attitudeGranted = true;
        await post({
          source: 'ATTITUDE',
          dp: attitudeDp,
          marks: attitudeMarks,
          note: `Thái độ tốt · ${input.attitudeReason}`,
          idempotencyKey: `attitude:${row.id}`,
        });
      } else {
        grade.warnings.push(warning('COACH_ATTITUDE_LIMIT'));
      }
    }
    return grade;
  }

  private async coachMayGrant(coachId: string): Promise<boolean> {
    const today = localDate(clock.now());
    const [used, perDay, perMonth] = await Promise.all([
      this.repo.attitudeGrants(coachId, startOfLocalDay(today), startOfLocalDay(monthStartOf(today))),
      this.settings.getNumber('points.coach_attitude_limit_per_day'),
      this.settings.getNumber('points.coach_attitude_limit_per_month'),
    ]);
    return used.day < perDay && used.month < perMonth;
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
      body: `Bạn vắng mặt ở ${titleOf(session)}. Không phát sinh DP/Marks cho buổi này.`,
      payload: { sessionId: session.id, attendanceId },
      dedupeKey: `attendance-absent:${attendanceId}`,
    });
  }

  private async tellBelowThreshold(
    memberId: string,
    session: ReviewSessionRow,
    attendanceId: string,
    threshold: number,
  ): Promise<void> {
    await this.notifier.notifyMember({
      userId: memberId,
      event: NotificationEvent.BELOW_THRESHOLD,
      title: 'CHƯA ĐẠT NGƯỠNG',
      body: `${titleOf(session)} chưa đạt tối thiểu ${threshold}% nên không phát sinh DP/Marks.`,
      payload: { sessionId: session.id, attendanceId },
      dedupeKey: `attendance-below:${attendanceId}`,
    });
  }

  /** Sent only when the session actually earned DP: the message states the amount. */
  private async tellCompleted(memberId: string, session: ReviewSessionRow, row: ReviewRow): Promise<void> {
    if (row.dpAwarded <= 0) return;
    await this.notifier.notifyFromTemplate(
      memberId,
      NotificationEvent.SESSION_COMPLETED,
      { dp: row.dpAwarded },
      {
        dedupeKey: `attendance-completed:${row.id}`,
        payload: { sessionId: session.id, attendanceId: row.id },
      },
    );
  }

  private result(
    sessionId: string,
    memberId: string,
    row: ReviewRow,
    refunded: boolean,
    warnings: ReviewWarning[],
  ): ReviewResult {
    return {
      attendanceId: row.id,
      sessionId,
      memberId,
      status: row.attendanceStatus,
      checkinAt: row.checkinAt,
      completionPercent: row.completionPercent,
      dpAwarded: row.dpAwarded,
      marksAwarded: row.marksAwarded,
      attitudeGranted: row.attitudeGranted,
      coachNote: row.coachNote,
      sessionRefunded: refunded,
      warnings,
    };
  }
}
