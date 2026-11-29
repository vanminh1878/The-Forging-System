import { sql } from '../../db/sql';
import type { AttendanceStatus } from './attendance.rules';

export interface ReviewSessionRow {
  id: string;
  title: string | null;
  status: string;
  startsAt: Date;
}

export interface ReviewRow {
  id: string;
  attendanceStatus: AttendanceStatus;
  checkinAt: Date | null;
  membershipId: string | null;
  completionPercent: number | null;
  dpAwarded: number;
  marksAwarded: number;
  coachNote: string | null;
}

export interface ReviewWrite {
  status: AttendanceStatus;
  note: string | null;
  /** Both null while the learner still waits for an evaluation. */
  reviewedBy: string | null;
  reviewedAt: Date | null;
}

const COLUMNS = `id, attendance_status, checkin_at, membership_id, completion_percent, dp_awarded, marks_awarded, coach_note`;

export class AttendanceRepository {
  /** Null unless the session exists and belongs to the coach. */
  ownSession(coachId: string, sessionId: string): Promise<ReviewSessionRow | null> {
    return sql.one(`SELECT id, title, status, starts_at FROM sessions WHERE id = $1 AND coach_id = $2`, [
      sessionId,
      coachId,
    ]);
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

  save(attendanceId: string, w: ReviewWrite): Promise<ReviewRow | null> {
    return sql.one(
      `UPDATE attendances
          SET attendance_status = $2, coach_note = $3, confirmed_by = $4, confirmed_at = $5,
              completion_percent = NULL, completed_on = NULL, updated_at = now()
        WHERE id = $1
        RETURNING ${COLUMNS}`,
      [attendanceId, w.status, w.note, w.reviewedBy, w.reviewedAt],
    );
  }
}
