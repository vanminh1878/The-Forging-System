import { sql } from '../../db/sql';

export interface PreviousPass {
  attendanceId: string;
  /** Local calendar date (YYYY-MM-DD) of that session. */
  completedOn: string;
}

/** Reads the learner's passed sessions (attendances.completed_on is set only when a session was passed). */
export class ComebackRepository {
  /** The learner's latest passed session that took place before `date`. */
  previousPass(memberId: string, date: string): Promise<PreviousPass | null> {
    return sql.one<PreviousPass>(
      `SELECT id AS attendance_id, completed_on
         FROM attendances
        WHERE member_id = $1 AND attendance_status = 'CONFIRMED_PASS' AND completed_on < $2
        ORDER BY completed_on DESC, confirmed_at DESC NULLS LAST
        LIMIT 1`,
      [memberId, date],
    );
  }
}
