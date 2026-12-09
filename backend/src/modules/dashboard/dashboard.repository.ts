import { sql } from '../../db/sql';

export interface DashboardScope {
  from: Date;
  to: Date;
  weekFrom: Date;
  now: Date;
  branchId: string | null;
}

export interface RiskMemberRow {
  memberId: string;
  fullName: string;
  lastAttendanceAt: Date | null;
  membershipEndsAt: string | null;
  sessionsRemaining: number | null;
}

export class DashboardRepository {
  async summary(scope: DashboardScope) {
    const params = [scope.from, scope.to, scope.weekFrom, scope.now, scope.branchId];
    const [overview, ranks, risks, redemptions, attendanceSeries] = await Promise.all([
      sql.one<{
        activeMembers: number;
        attendedMembers: number;
        attendanceCount: number;
        weeklyActiveMembers: number;
        challengeCompleted: number;
        challengeParticipants: number;
        weeklyGoalMembers: number;
        streak4Members: number;
        streak8Members: number;
        streak12Members: number;
        marksIssued: number;
        marksRedeemed: number;
        marksCirculating: number;
        giftCostVnd: number;
        renewalsCompleted: number;
        renewalRequests: number;
        comebacks: number;
        pendingRedemptions: number;
        deliveredRedemptions: number;
        totalStock: number;
        outOfStockRewards: number;
      }>(
        `WITH scoped_members AS (
           SELECT m.user_id FROM members m
            WHERE m.status='ACTIVE' AND m.duplicate_of_member_id IS NULL
              AND ($5::uuid IS NULL OR m.home_branch_id=$5)
          ), scoped_attendance AS (
            SELECT a.member_id,s.starts_at FROM attendances a JOIN sessions s ON s.id=a.session_id
              JOIN scoped_members sm ON sm.user_id=a.member_id
             WHERE a.attendance_status='CONFIRMED_PASS' AND s.starts_at >= $1 AND s.starts_at < $2
               AND ($5::uuid IS NULL OR s.branch_id=$5)
          ), scoped_weekly_attendance AS (
            SELECT a.member_id FROM attendances a JOIN sessions s ON s.id=a.session_id
              JOIN scoped_members sm ON sm.user_id=a.member_id
             WHERE a.attendance_status='CONFIRMED_PASS' AND s.starts_at >= $3 AND s.starts_at < $4
              AND ($5::uuid IS NULL OR s.branch_id=$5)
         ), scoped_points AS (
           SELECT pt.* FROM point_transactions pt JOIN scoped_members sm ON sm.user_id=pt.member_id
            WHERE pt.status='POSTED' AND pt.occurred_at >= $1 AND pt.occurred_at < $2
         )
         SELECT
           (SELECT count(*)::int FROM scoped_members) AS active_members,
            (SELECT count(DISTINCT member_id)::int FROM scoped_attendance) AS attended_members,
            (SELECT count(*)::int FROM scoped_attendance) AS attendance_count,
           (SELECT count(DISTINCT member_id)::int FROM scoped_weekly_attendance) AS weekly_active_members,
           (SELECT count(*)::int FROM challenge_participations p JOIN challenges c ON c.id=p.challenge_id
              WHERE p.status='REWARDED' AND p.completed_at >= $1 AND p.completed_at < $2) AS challenge_completed,
           (SELECT count(*)::int FROM challenge_participations p JOIN challenges c ON c.id=p.challenge_id
              WHERE p.joined_at >= $1 AND p.joined_at < $2) AS challenge_participants,
            (SELECT count(*)::int FROM (SELECT member_id FROM scoped_weekly_attendance GROUP BY member_id HAVING count(*) >= 3) goals) AS weekly_goal_members,
            (SELECT count(*)::int FROM members m JOIN scoped_members sm ON sm.user_id=m.user_id WHERE m.current_streak_weeks >= 4) AS streak_4_members,
            (SELECT count(*)::int FROM members m JOIN scoped_members sm ON sm.user_id=m.user_id WHERE m.current_streak_weeks >= 8) AS streak_8_members,
            (SELECT count(*)::int FROM members m JOIN scoped_members sm ON sm.user_id=m.user_id WHERE m.current_streak_weeks >= 12) AS streak_12_members,
           (SELECT COALESCE(sum(marks_amount) FILTER (WHERE marks_amount > 0),0)::int FROM scoped_points) AS marks_issued,
           (SELECT COALESCE(-sum(marks_amount) FILTER (WHERE source='ARMORY_REDEEM'),0)::int FROM scoped_points) AS marks_redeemed,
            (SELECT COALESCE(sum(m.marks_balance),0)::int FROM members m JOIN scoped_members sm ON sm.user_id=m.user_id) AS marks_circulating,
            (SELECT COALESCE(sum(rw.cost_vnd),0)::int FROM redemptions d JOIN rewards rw ON rw.id=d.reward_id WHERE d.status='DELIVERED' AND d.decided_at >= $1 AND d.decided_at < $2 AND ($5::uuid IS NULL OR d.pickup_branch_id=$5)) AS gift_cost_vnd,
           (SELECT count(*)::int FROM renewal_requests WHERE status='COMPLETED' AND handled_at >= $1 AND handled_at < $2) AS renewals_completed,
           (SELECT count(*)::int FROM renewal_requests WHERE created_at >= $1 AND created_at < $2) AS renewal_requests,
            (SELECT count(DISTINCT returning.member_id)::int
               FROM scoped_attendance returning
              WHERE EXISTS (
                SELECT 1 FROM attendances earlier
                  JOIN sessions earlier_session ON earlier_session.id=earlier.session_id
                 WHERE earlier.member_id=returning.member_id
                   AND earlier.attendance_status='CONFIRMED_PASS'
                   AND earlier_session.starts_at <= returning.starts_at - interval '14 days'
              )
                AND NOT EXISTS (
                  SELECT 1 FROM attendances recent
                    JOIN sessions recent_session ON recent_session.id=recent.session_id
                   WHERE recent.member_id=returning.member_id
                     AND recent.attendance_status='CONFIRMED_PASS'
                     AND recent_session.starts_at > returning.starts_at - interval '14 days'
                     AND recent_session.starts_at < returning.starts_at
                )) AS comebacks,
            (SELECT count(*)::int FROM redemptions WHERE status IN ('PENDING_PICKUP','READY_PICKUP') AND requested_at >= $1 AND requested_at < $2 AND ($5::uuid IS NULL OR pickup_branch_id=$5)) AS pending_redemptions,
            (SELECT count(*)::int FROM redemptions WHERE status='DELIVERED' AND decided_at >= $1 AND decided_at < $2 AND ($5::uuid IS NULL OR pickup_branch_id=$5)) AS delivered_redemptions,
            (SELECT COALESCE(sum(stock),0)::int FROM rewards WHERE is_active) AS total_stock,
            (SELECT count(*)::int FROM rewards WHERE is_active AND stock=0) AS out_of_stock_rewards`,
        params,
      ),
      sql.many<{ rankOrder: number; rankName: string; memberCount: number }>(
        `SELECT r.rank_order,r.name_vi AS rank_name,count(m.user_id)::int AS member_count
           FROM ranks r LEFT JOIN members m ON m.current_rank_id=r.id AND m.status='ACTIVE' AND m.duplicate_of_member_id IS NULL
             AND ($1::uuid IS NULL OR m.home_branch_id=$1)
          GROUP BY r.id,r.rank_order,r.name_vi ORDER BY r.rank_order`,
        [scope.branchId],
      ),
      this.riskMembers(scope),
      sql.many<{ rewardName: string; status: string; count: number }>(
        `SELECT r.name AS reward_name,d.status,count(*)::int FROM redemptions d JOIN rewards r ON r.id=d.reward_id
          WHERE d.requested_at >= $1 AND d.requested_at < $2 AND ($3::uuid IS NULL OR d.pickup_branch_id=$3)
          GROUP BY r.name,d.status ORDER BY count(*) DESC,r.name LIMIT 8`,
        [scope.from, scope.to, scope.branchId],
      ),
      sql.many<{ day: string; attendanceCount: number }>(
        `WITH days AS (
           SELECT generate_series(
             ($1::timestamptz AT TIME ZONE 'Asia/Ho_Chi_Minh')::date,
             (($2::timestamptz AT TIME ZONE 'Asia/Ho_Chi_Minh')::date - 1),
             interval '1 day'
           )::date AS day
         )
         SELECT to_char(days.day, 'YYYY-MM-DD') AS day, count(a.id)::int AS attendance_count
           FROM days
           LEFT JOIN sessions s ON (s.starts_at AT TIME ZONE 'Asia/Ho_Chi_Minh')::date = days.day
             AND ($3::uuid IS NULL OR s.branch_id = $3)
           LEFT JOIN attendances a ON a.session_id = s.id AND a.attendance_status = 'CONFIRMED_PASS'
          GROUP BY days.day
          ORDER BY days.day`,
        [scope.from, scope.to, scope.branchId],
      ),
    ]);
    return { overview: overview!, ranks, risks, redemptions, attendanceSeries };
  }

  riskMembers(scope: DashboardScope): Promise<RiskMemberRow[]> {
    return sql.many<RiskMemberRow>(
      `SELECT m.user_id AS member_id,u.full_name,max(a.checkin_at) AS last_attendance_at,
              to_char(ms.end_date,'YYYY-MM-DD') AS membership_ends_at,
              CASE WHEN ms.total_sessions IS NULL THEN NULL ELSE ms.total_sessions-ms.used_sessions END AS sessions_remaining
         FROM members m JOIN users u ON u.id=m.user_id
         LEFT JOIN attendances a ON a.member_id=m.user_id AND a.attendance_status='CONFIRMED_PASS'
         LEFT JOIN LATERAL (
           SELECT end_date,total_sessions,used_sessions FROM memberships
            WHERE member_id=m.user_id AND status='ACTIVE' ORDER BY start_date DESC LIMIT 1
         ) ms ON true
        WHERE m.status='ACTIVE' AND m.duplicate_of_member_id IS NULL AND ($2::uuid IS NULL OR m.home_branch_id=$2)
        GROUP BY m.user_id,u.full_name,ms.end_date,ms.total_sessions,ms.used_sessions
        HAVING max(a.checkin_at) IS NULL OR max(a.checkin_at) < $1::timestamptz - interval '14 days'
            OR ms.end_date <= ($1::timestamptz AT TIME ZONE 'Asia/Ho_Chi_Minh')::date + 10
           OR (ms.total_sessions IS NOT NULL AND ms.total_sessions-ms.used_sessions <= 3)
        ORDER BY max(a.checkin_at) NULLS FIRST,ms.end_date NULLS LAST LIMIT 20`,
      [scope.now, scope.branchId],
    );
  }

  riskMember(memberId: string, scope: DashboardScope): Promise<RiskMemberRow | null> {
    return sql.one<RiskMemberRow>(`SELECT * FROM (${this.riskMembersSql()}) risks WHERE member_id=$3`, [
      scope.now,
      scope.branchId,
      memberId,
    ]);
  }

  riskMembersPage(scope: DashboardScope, query?: string): Promise<RiskMemberRow[]> {
    return sql.many<RiskMemberRow>(
      `SELECT m.user_id AS member_id,u.full_name,max(a.checkin_at) AS last_attendance_at,
              to_char(ms.end_date,'YYYY-MM-DD') AS membership_ends_at,
              CASE WHEN ms.total_sessions IS NULL THEN NULL ELSE ms.total_sessions-ms.used_sessions END AS sessions_remaining
         FROM members m JOIN users u ON u.id=m.user_id
         LEFT JOIN attendances a ON a.member_id=m.user_id AND a.attendance_status='CONFIRMED_PASS'
         LEFT JOIN LATERAL (
           SELECT end_date,total_sessions,used_sessions FROM memberships
            WHERE member_id=m.user_id AND status='ACTIVE' ORDER BY start_date DESC LIMIT 1
         ) ms ON true
        WHERE m.status='ACTIVE' AND m.duplicate_of_member_id IS NULL
          AND ($2::uuid IS NULL OR m.home_branch_id=$2)
          AND ($3::text IS NULL OR u.full_name ILIKE '%' || $3 || '%')
        GROUP BY m.user_id,u.full_name,ms.end_date,ms.total_sessions,ms.used_sessions
       HAVING max(a.checkin_at) IS NULL OR max(a.checkin_at) < $1::timestamptz - interval '14 days'
           OR ms.end_date <= ($1::timestamptz AT TIME ZONE 'Asia/Ho_Chi_Minh')::date + 10
           OR (ms.total_sessions IS NOT NULL AND ms.total_sessions-ms.used_sessions <= 3)
        ORDER BY max(a.checkin_at) NULLS FIRST,ms.end_date NULLS LAST, u.full_name
        LIMIT 100`,
      [scope.now, scope.branchId, query?.trim() || null],
    );
  }

  private riskMembersSql(): string {
    return `SELECT m.user_id AS member_id,u.full_name,max(a.checkin_at) AS last_attendance_at,
              to_char(ms.end_date,'YYYY-MM-DD') AS membership_ends_at,
              CASE WHEN ms.total_sessions IS NULL THEN NULL ELSE ms.total_sessions-ms.used_sessions END AS sessions_remaining
         FROM members m JOIN users u ON u.id=m.user_id
         LEFT JOIN attendances a ON a.member_id=m.user_id AND a.attendance_status='CONFIRMED_PASS'
         LEFT JOIN LATERAL (SELECT end_date,total_sessions,used_sessions FROM memberships WHERE member_id=m.user_id AND status='ACTIVE' ORDER BY start_date DESC LIMIT 1) ms ON true
        WHERE m.status='ACTIVE' AND m.duplicate_of_member_id IS NULL AND ($2::uuid IS NULL OR m.home_branch_id=$2)
        GROUP BY m.user_id,u.full_name,ms.end_date,ms.total_sessions,ms.used_sessions
       HAVING max(a.checkin_at) IS NULL OR max(a.checkin_at) < $1::timestamptz - interval '14 days'
           OR ms.end_date <= ($1::timestamptz AT TIME ZONE 'Asia/Ho_Chi_Minh')::date + 10
           OR (ms.total_sessions IS NOT NULL AND ms.total_sessions-ms.used_sessions <= 3)`;
  }
}
