import { sql } from '../../db/sql';

export interface PeriodFilter {
  /** Instants bounding the period: `from` included, `until` excluded. */
  from: Date | null;
  until: Date | null;
  status: string | null;
}

export interface AttendanceTotals {
  total: number;
  passed: number;
  dp: number;
  marks: number;
  attitude: number;
}

export interface HistoryRow {
  attendanceId: string;
  sessionId: string;
  sessionTitle: string | null;
  sessionType: string;
  isExam: boolean;
  startsAt: Date;
  branchId: string;
  branchName: string;
  memberId: string;
  memberCode: string;
  memberName: string;
  avatarUrl: string | null;
  status: string;
  completionPercent: number | null;
  dpAwarded: number;
  marksAwarded: number;
  attitudeGranted: boolean;
  attitudeReason: string | null;
  coachNote: string | null;
  confirmedAt: Date;
}

const TOTALS = `count(*)::int AS total,
  count(*) FILTER (WHERE a.attendance_status = 'CONFIRMED_PASS')::int AS passed,
  COALESCE(sum(a.dp_awarded), 0)::int AS dp, COALESCE(sum(a.marks_awarded), 0)::int AS marks,
  count(*) FILTER (WHERE a.attitude_granted)::int AS attitude`;

// $1 coach, $2 from, $3 until, $4 status
const HISTORY_FROM = `attendances a
  JOIN sessions s ON s.id = a.session_id
 WHERE a.confirmed_by = $1 AND a.confirmed_at IS NOT NULL
   AND ($2::timestamptz IS NULL OR a.confirmed_at >= $2)
   AND ($3::timestamptz IS NULL OR a.confirmed_at < $3)
   AND ($4::text IS NULL OR a.attendance_status = $4)`;

export interface WorkLogRow {
  attendanceId: string;
  sessionId: string;
  sessionTitle: string | null;
  sessionType: string;
  isExam: boolean;
  startsAt: Date;
  endsAt: Date;
  branchId: string;
  branchName: string;
  coachId: string;
  coachName: string;
  lessonPlanId: string | null;
  lessonPlanTitle: string | null;
  status: string;
  checkinAt: Date | null;
  completionPercent: number | null;
  dpAwarded: number;
  marksAwarded: number;
  attitudeGranted: boolean;
  attitudeReason: string | null;
  coachNote: string | null;
  confirmedAt: Date | null;
}

// $1 member, $2 from, $3 until, $4 status. A registration nobody has acted on is not training history.
const WORK_LOG_FROM = `attendances a
  JOIN sessions s ON s.id = a.session_id
 WHERE a.member_id = $1 AND a.attendance_status <> 'UPCOMING'
   AND ($2::timestamptz IS NULL OR s.starts_at >= $2)
   AND ($3::timestamptz IS NULL OR s.starts_at < $3)
   AND ($4::text IS NULL OR a.attendance_status = $4)`;

const params = (ownerId: string, f: PeriodFilter) => [ownerId, f.from, f.until, f.status];

/** Read side of the attendance module. */
export class AttendanceQueryRepository {
  history(coachId: string, f: PeriodFilter, limit: number, offset: number): Promise<HistoryRow[]> {
    return sql.many(
      `SELECT h.*, b.name AS branch_name, m.member_code, u.full_name AS member_name, u.avatar_url
         FROM (SELECT a.id AS attendance_id, s.id AS session_id, s.title AS session_title,
                      s.session_type_code AS session_type, s.is_exam, s.starts_at, s.branch_id, a.member_id,
                      a.attendance_status AS status, a.completion_percent, a.dp_awarded, a.marks_awarded,
                      a.attitude_granted, a.attitude_reason, a.coach_note, a.confirmed_at
                 FROM ${HISTORY_FROM}
                ORDER BY a.confirmed_at DESC, a.id
                LIMIT $5 OFFSET $6) h
         JOIN branches b ON b.id = h.branch_id
         JOIN members m ON m.user_id = h.member_id
         JOIN users u ON u.id = h.member_id
        ORDER BY h.confirmed_at DESC, h.attendance_id`,
      [...params(coachId, f), limit, offset],
    );
  }

  async historyTotals(coachId: string, f: PeriodFilter): Promise<AttendanceTotals> {
    const row = await sql.one<AttendanceTotals>(`SELECT ${TOTALS} FROM ${HISTORY_FROM}`, params(coachId, f));
    return row as AttendanceTotals;
  }

  workLog(memberId: string, f: PeriodFilter, limit: number, offset: number): Promise<WorkLogRow[]> {
    return sql.many(
      `SELECT w.*, b.name AS branch_name, u.full_name AS coach_name, lp.title AS lesson_plan_title
         FROM (SELECT a.id AS attendance_id, s.id AS session_id, s.title AS session_title,
                      s.session_type_code AS session_type, s.is_exam, s.starts_at, s.ends_at, s.branch_id, s.coach_id,
                      s.lesson_plan_id, a.attendance_status AS status, a.checkin_at, a.completion_percent,
                      a.dp_awarded, a.marks_awarded, a.attitude_granted, a.attitude_reason, a.coach_note,
                      a.confirmed_at
                 FROM ${WORK_LOG_FROM}
                ORDER BY s.starts_at DESC, a.id
                LIMIT $5 OFFSET $6) w
         JOIN branches b ON b.id = w.branch_id
         JOIN users u ON u.id = w.coach_id
         LEFT JOIN lesson_plans lp ON lp.id = w.lesson_plan_id
        ORDER BY w.starts_at DESC, w.attendance_id`,
      [...params(memberId, f), limit, offset],
    );
  }

  async workLogTotals(memberId: string, f: PeriodFilter): Promise<AttendanceTotals> {
    const row = await sql.one<AttendanceTotals>(
      `SELECT ${TOTALS} FROM ${WORK_LOG_FROM}`,
      params(memberId, f),
    );
    return row as AttendanceTotals;
  }
}
