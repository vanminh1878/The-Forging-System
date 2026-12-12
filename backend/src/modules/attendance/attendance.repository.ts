import { sql } from '../../db/sql';
import type { AcademyResult, AttendanceStatus } from './attendance.rules';

export interface ReviewSessionRow {
  id: string;
  branchId: string;
  title: string | null;
  status: string;
  sessionType: string;
  isExam: boolean;
  startsAt: Date;
  /** Null: the configured default applies. */
  graceMinutes: number | null;
  maxDp: number;
  /** False for events (workshop, sparring) that may be completed next to a regular session. */
  countsDailyLimit: boolean;
}

export interface ReviewRow {
  id: string;
  attendanceStatus: AttendanceStatus;
  checkinAt: Date | null;
  membershipId: string | null;
  completionPercent: number | null;
  dpAwarded: number;
  marksAwarded: number;
  attitudeGranted: boolean;
  coachNote: string | null;
  countsDailyLimit: boolean;
  academyResult: AcademyResult | null;
  academyNote: string | null;
}

export interface ReviewWrite {
  status: AttendanceStatus;
  note: string | null;
  reviewedBy: string;
  reviewedAt: Date;
  completionPercent: number | null;
  /** Local date of a passed session, else null. */
  completedOn: string | null;
  /** True for the one pass per day the daily limit counts. */
  countsDailyLimit: boolean;
  dpAwarded: number;
  marksAwarded: number;
  attitudeGranted: boolean;
  attitudeReason: string | null;
}

export interface DayPasses {
  /** Another pass of that day already fills the daily limit. */
  limitUsed: boolean;
  /** Session Marks were already paid for that day. */
  marksPaid: boolean;
}

const COLUMNS = `id, attendance_status, checkin_at, membership_id, completion_percent, dp_awarded, marks_awarded,
  attitude_granted, coach_note, counts_daily_limit, academy_result, academy_note`;

export class AttendanceRepository {
  /** Null unless the session exists and belongs to the coach. */
  ownSession(coachId: string, sessionId: string): Promise<ReviewSessionRow | null> {
    return sql.one(
      `SELECT s.id, s.branch_id, s.title, s.status, s.session_type_code AS session_type, s.is_exam, s.starts_at,
              s.on_time_grace_minutes AS grace_minutes, COALESCE(s.max_dp_override, st.max_dp) AS max_dp,
              COALESCE(s.counts_daily_limit, st.counts_daily_limit) AS counts_daily_limit
         FROM sessions s
         JOIN session_types st ON st.tenant_id = s.tenant_id AND st.code = s.session_type_code
        WHERE s.id = $1 AND s.coach_id = $2`,
      [sessionId, coachId],
    );
  }

  /** Same roster rule as the coach roster (CLS-05): an attendance row, or enrolled in the class on that local date. */
  async onRoster(sessionId: string, memberId: string, timezone: string): Promise<boolean> {
    const hit = await sql.scalar<boolean>(
      `SELECT EXISTS (
         SELECT 1 FROM sessions s
          WHERE s.id = $1 AND (
            EXISTS (SELECT 1 FROM attendances a WHERE a.session_id = s.id AND a.member_id = $2)
            OR EXISTS (SELECT 1 FROM class_enrollments e
                        WHERE e.class_id = s.class_id AND e.member_id = $2 AND e.status <> 'CANCELLED'
                          AND (s.starts_at AT TIME ZONE $3)::date >= e.start_date
                          AND (e.end_date IS NULL OR (s.starts_at AT TIME ZONE $3)::date <= e.end_date))))`,
      [sessionId, memberId, timezone],
    );
    return hit === true;
  }

  /** An enrolled learner may have no row yet; creating it is harmless if the review is then refused (rollback). */
  ensureRow(sessionId: string, memberId: string): Promise<number> {
    return sql.exec(
      `INSERT INTO attendances (tenant_id, session_id, member_id)
       VALUES (current_setting('app.current_tenant_id')::uuid, $1, $2)
       ON CONFLICT (session_id, member_id) DO NOTHING`,
      [sessionId, memberId],
    );
  }

  /** Locked until the transaction ends: serialises double taps and a check-in racing the review. */
  lock(sessionId: string, memberId: string): Promise<ReviewRow | null> {
    return sql.one(`SELECT ${COLUMNS} FROM attendances WHERE session_id = $1 AND member_id = $2 FOR UPDATE`, [
      sessionId,
      memberId,
    ]);
  }

  /** Serialises passes of one learner, so two coaches cannot both count the same day. */
  lockMember(memberId: string): Promise<number> {
    return sql.exec(`SELECT 1 FROM members WHERE user_id = $1 FOR UPDATE`, [memberId]);
  }

  async dayPasses(memberId: string, date: string, exceptAttendanceId: string): Promise<DayPasses> {
    const row = await sql.one<DayPasses>(
      `SELECT COALESCE(bool_or(a.counts_daily_limit), false) AS limit_used,
              COALESCE(bool_or(EXISTS (SELECT 1 FROM point_transactions t
                                        WHERE t.attendance_id = a.id AND t.source = 'SESSION' AND t.marks_amount > 0)),
                       false) AS marks_paid
         FROM attendances a
        WHERE a.member_id = $1 AND a.completed_on = $2 AND a.attendance_status = 'CONFIRMED_PASS' AND a.id <> $3`,
      [memberId, date, exceptAttendanceId],
    );
    return row as DayPasses;
  }

  /** Held until the transaction ends: a coach's attitude grants are counted and written one request at a time. */
  lockCoachGrants(coachId: string): Promise<number> {
    return sql.exec(`SELECT pg_advisory_xact_lock(hashtextextended('attitude:' || $1, 0))`, [coachId]);
  }

  async attitudeGrants(
    coachId: string,
    dayStart: Date,
    monthStart: Date,
  ): Promise<{ day: number; month: number }> {
    const row = await sql.one<{ day: number; month: number }>(
      `SELECT count(*) FILTER (WHERE confirmed_at >= $2)::int AS day, count(*)::int AS month
         FROM attendances
        WHERE confirmed_by = $1 AND attitude_granted AND confirmed_at >= $3`,
      [coachId, dayStart, monthStart],
    );
    return row as { day: number; month: number };
  }

  save(attendanceId: string, w: ReviewWrite): Promise<ReviewRow | null> {
    return sql.one(
      `UPDATE attendances
          SET attendance_status = $2, coach_note = $3, confirmed_by = $4, confirmed_at = $5, completion_percent = $6,
              completed_on = $7, counts_daily_limit = $8, dp_awarded = $9, marks_awarded = $10,
              attitude_granted = $11, attitude_reason = $12, updated_at = now()
        WHERE id = $1
        RETURNING ${COLUMNS}`,
      [
        attendanceId,
        w.status,
        w.note,
        w.reviewedBy,
        w.reviewedAt,
        w.completionPercent,
        w.completedOn,
        w.countsDailyLimit,
        w.dpAwarded,
        w.marksAwarded,
        w.attitudeGranted,
        w.attitudeReason,
      ],
    );
  }

  /** Adds the Academy points to the session totals the learner and the coach see. */
  saveAcademyResult(
    attendanceId: string,
    w: { result: AcademyResult; note: string | null; dp: number; marks: number },
  ): Promise<ReviewRow | null> {
    return sql.one(
      `UPDATE attendances
          SET academy_result = $2, academy_note = $3, dp_awarded = dp_awarded + $4, marks_awarded = marks_awarded + $5,
              updated_at = now()
        WHERE id = $1
        RETURNING ${COLUMNS}`,
      [attendanceId, w.result, w.note, w.dp, w.marks],
    );
  }

  saveNote(attendanceId: string, note: string | null): Promise<ReviewRow | null> {
    return sql.one(
      `UPDATE attendances SET coach_note = $2, updated_at = now() WHERE id = $1 RETURNING ${COLUMNS}`,
      [attendanceId, note],
    );
  }

  touchCompletedSession(memberId: string, sessionStart: Date): Promise<number> {
    return sql.exec(
      `UPDATE members
          SET last_completed_session_at = GREATEST(COALESCE(last_completed_session_at, $2), $2), updated_at = now()
        WHERE user_id = $1`,
      [memberId, sessionStart],
    );
  }
}
