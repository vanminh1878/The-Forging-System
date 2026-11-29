import { sql } from '../../db/sql';

/** A package that can end: the ACTIVE row of a member, with what is needed to decide whether it is over. */
export interface OpenPackageRow {
  id: string;
  packageTypeId: string;
  packageName: string;
  endDate: string | null;
  totalSessions: number | null;
  usedSessions: number;
  expireOnZero: boolean;
  /** A charged session still waits for the coach, who may mark it absent and give the session back. */
  awaitingCoach: boolean;
}

export interface ScheduledPackageRow {
  id: string;
  packageTypeId: string;
  packageName: string;
  startDate: string;
  endDate: string | null;
}

export interface EndedPackageRow {
  id: string;
  status: 'COMPLETED' | 'EXPIRED';
  packageName: string;
  /** When the package was closed. */
  endedAt: Date;
  /** Used up, not past its end date, and a session is still waiting for the coach. */
  awaitingCoach: boolean;
}

export interface LifecycleMemberRow {
  fullName: string;
  status: 'ACTIVE' | 'FROZEN' | 'INACTIVE';
  statusSince: Date | null;
}

const AWAITING_COACH = `EXISTS (SELECT 1 FROM attendances a
                                 WHERE a.membership_id = ms.id AND a.attendance_status = 'AWAITING_COACH')`;

/** SQL of the package lifecycle jobs. Every statement runs in the job's tenant transaction. */
export class MembershipLifecycleRepository {
  /**
   * Members the expiry job has to look at: an ACTIVE package past its end date or out of sessions,
   * a queued package with nothing running, or an ACTIVE account whose last package closed after the
   * account last changed status (so a manual re-opening by staff is left alone).
   */
  async expiryCandidates(today: string): Promise<string[]> {
    const rows = await sql.many<{ id: string }>(
      `SELECT m.user_id AS id
         FROM members m
        WHERE m.duplicate_of_member_id IS NULL
          AND (
            EXISTS (SELECT 1 FROM memberships ms JOIN package_types pt ON pt.id = ms.package_type_id
                     WHERE ms.member_id = m.user_id AND ms.status = 'ACTIVE'
                       AND (ms.end_date < $1::date
                            OR (pt.expire_on_zero_sessions AND ms.used_sessions >= ms.total_sessions
                                AND NOT ${AWAITING_COACH})))
            OR (NOT EXISTS (SELECT 1 FROM memberships a WHERE a.member_id = m.user_id AND a.status = 'ACTIVE')
                AND (EXISTS (SELECT 1 FROM memberships q WHERE q.member_id = m.user_id AND q.status = 'SCHEDULED')
                     OR (m.status = 'ACTIVE'
                         AND EXISTS (SELECT 1 FROM memberships e
                                      WHERE e.member_id = m.user_id AND e.status IN ('COMPLETED', 'EXPIRED')
                                        AND (m.status_since IS NULL
                                             OR COALESCE(e.expired_at, e.updated_at) > m.status_since)))))
          )
        ORDER BY m.user_id`,
      [today],
    );
    return rows.map((r) => r.id);
  }

  /** Locks the member row so the job cannot interleave with an activation or a cancellation. */
  lockMember(memberId: string): Promise<LifecycleMemberRow | null> {
    return sql.one<LifecycleMemberRow>(
      `SELECT u.full_name, m.status, m.status_since
         FROM members m JOIN users u ON u.id = m.user_id
        WHERE m.user_id = $1 FOR UPDATE OF m`,
      [memberId],
    );
  }

  activePackage(memberId: string): Promise<OpenPackageRow | null> {
    return sql.one<OpenPackageRow>(
      `SELECT ms.id, ms.package_type_id, pt.name AS package_name, to_char(ms.end_date, 'YYYY-MM-DD') AS end_date,
              ms.total_sessions, ms.used_sessions, pt.expire_on_zero_sessions AS expire_on_zero,
              ${AWAITING_COACH} AS awaiting_coach
         FROM memberships ms JOIN package_types pt ON pt.id = ms.package_type_id
        WHERE ms.member_id = $1 AND ms.status = 'ACTIVE'
          FOR UPDATE OF ms`,
      [memberId],
    );
  }

  scheduledPackage(memberId: string): Promise<ScheduledPackageRow | null> {
    return sql.one<ScheduledPackageRow>(
      `SELECT ms.id, ms.package_type_id, pt.name AS package_name,
              to_char(ms.start_date, 'YYYY-MM-DD') AS start_date, to_char(ms.end_date, 'YYYY-MM-DD') AS end_date
         FROM memberships ms JOIN package_types pt ON pt.id = ms.package_type_id
        WHERE ms.member_id = $1 AND ms.status = 'SCHEDULED'
          FOR UPDATE OF ms`,
      [memberId],
    );
  }

  /** The package that closed most recently. */
  lastEndedPackage(memberId: string, today: string): Promise<EndedPackageRow | null> {
    return sql.one<EndedPackageRow>(
      `SELECT ms.id, ms.status, pt.name AS package_name, COALESCE(ms.expired_at, ms.updated_at) AS ended_at,
              (ms.status = 'COMPLETED' AND (ms.end_date IS NULL OR ms.end_date >= $2::date)
               AND ${AWAITING_COACH}) AS awaiting_coach
         FROM memberships ms JOIN package_types pt ON pt.id = ms.package_type_id
        WHERE ms.member_id = $1 AND ms.status IN ('COMPLETED', 'EXPIRED')
        ORDER BY ended_at DESC, ms.id
        LIMIT 1`,
      [memberId, today],
    );
  }

  async completePackage(id: string, now: Date): Promise<void> {
    await sql.exec(`UPDATE memberships SET status = 'COMPLETED', updated_at = $2 WHERE id = $1`, [id, now]);
  }

  async activateScheduled(input: {
    id: string;
    startDate: string;
    endDate: string | null;
    now: Date;
  }): Promise<void> {
    await sql.exec(
      `UPDATE memberships SET status = 'ACTIVE', start_date = $2, end_date = $3, activated_at = $4, updated_at = $4
        WHERE id = $1 AND status = 'SCHEDULED'`,
      [input.id, input.startDate, input.endDate, input.now],
    );
  }
}
