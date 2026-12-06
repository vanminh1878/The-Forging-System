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

/** A learner without a running or queued package, with the dates the inactivity period can count from. */
export interface QuietMemberRow {
  id: string;
  fullName: string;
  joinedAt: Date;
  lastActivityAt: Date | null;
  /** When staff re-opened the account (null unless it is ACTIVE because of that). */
  reopenedAt: Date | null;
  /** Local date the last package that ran came to an end. */
  lastPackageEnd: string | null;
}

/** A running package of an active learner who has not renewed yet. */
export interface ReminderRow {
  membershipId: string;
  memberId: string;
  fullName: string;
  rankName: string | null;
  endDate: string | null;
  totalSessions: number | null;
  usedSessions: number;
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

  /**
   * Learners who may turn inactive: no running or queued package, no staff role, no sign of life
   * since `quietSince`. Dates are evaluated in `timeZone`.
   */
  quietMembers(quietSince: Date, timeZone: string): Promise<QuietMemberRow[]> {
    return sql.many<QuietMemberRow>(
      `SELECT m.user_id AS id, u.full_name, m.joined_at, m.last_activity_at,
              CASE WHEN m.status = 'ACTIVE' AND m.status_changed_via IN ('MANUAL', 'RENEWAL')
                   THEN m.status_since END AS reopened_at,
              (SELECT to_char(max(CASE ms.status
                        WHEN 'EXPIRED' THEN LEAST(ms.end_date, (ms.expired_at AT TIME ZONE $2)::date)
                        ELSE (ms.updated_at AT TIME ZONE $2)::date END), 'YYYY-MM-DD')
                 FROM memberships ms
                WHERE ms.member_id = m.user_id
                  AND (ms.status IN ('EXPIRED', 'COMPLETED')
                       OR (ms.status = 'CANCELLED' AND ms.start_date <= (ms.updated_at AT TIME ZONE $2)::date))
              ) AS last_package_end
         FROM members m JOIN users u ON u.id = m.user_id
        WHERE m.status <> 'INACTIVE' AND m.duplicate_of_member_id IS NULL
          AND GREATEST(m.joined_at, m.last_activity_at) < $1
          AND NOT EXISTS (SELECT 1 FROM memberships o
                           WHERE o.member_id = m.user_id AND o.status IN ('ACTIVE', 'SCHEDULED'))
          AND NOT EXISTS (SELECT 1 FROM user_roles r
                           WHERE r.user_id = m.user_id AND r.revoked_at IS NULL AND r.role_code <> 'MEMBER')
        ORDER BY m.user_id`,
      [quietSince, timeZone],
    );
  }

  /** ACTIVE packages of ACTIVE learners without a queued follow-on. */
  reminderCandidates(): Promise<ReminderRow[]> {
    return sql.many<ReminderRow>(
      `SELECT ms.id AS membership_id, m.user_id AS member_id, u.full_name, r.name_en AS rank_name,
              to_char(ms.end_date, 'YYYY-MM-DD') AS end_date, ms.total_sessions, ms.used_sessions
         FROM memberships ms
         JOIN members m ON m.user_id = ms.member_id
         JOIN users u ON u.id = m.user_id
         LEFT JOIN ranks r ON r.id = m.current_rank_id
        WHERE ms.status = 'ACTIVE' AND m.status = 'ACTIVE' AND m.duplicate_of_member_id IS NULL
          AND NOT EXISTS (SELECT 1 FROM memberships q WHERE q.member_id = m.user_id AND q.status = 'SCHEDULED')
        ORDER BY u.full_name, m.user_id`,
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
