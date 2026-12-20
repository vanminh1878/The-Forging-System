import { sql } from '../../db/sql';

export interface DashboardScope {
  from: Date;
  to: Date;
  weekFrom: Date;
  now: Date;
  branchId: string | null;
  branchIds?: string[];
  classId?: string | null;
  chartFrom?: Date;
  chartTo?: Date;
}

export interface RiskMemberRow {
  memberId: string;
  fullName: string;
  lastAttendanceAt: Date | null;
  membershipEndsAt: string | null;
  membershipName: string | null;
  sessionsRemaining: number | null;
}

export class DashboardRepository {
  async summary(scope: DashboardScope) {
    const branches = scope.branchIds ?? (scope.branchId ? [scope.branchId] : []);
    const params = [scope.from, scope.to, scope.weekFrom, scope.now, branches];
    const [
      overview,
      ranks,
      risks,
      redemptions,
      attendanceSeries,
      riskCount,
      monthlyAttendanceSeries,
      renewalClasses,
      renewalClassUnknown,
    ] = await Promise.all([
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
        giftCostVnd: string | null;
        giftCostUnknownCount: number;
        renewalsCompleted: number;
        renewalRequests: number;
        unknownCompletionCount: number;
        withStreakTotal: number;
        withStreakRenewed: number;
        withoutStreakTotal: number;
        withoutStreakRenewed: number;
        unknownStreakTotal: number;
        comebacks: number;
        pendingRedemptions: number;
        pendingRenewals: number;
        deliveredRedemptions: number;
        totalStock: number;
        outOfStockRewards: number;
      }>(
        `WITH scoped_members AS (
           SELECT m.user_id FROM members m
            WHERE m.status='ACTIVE' AND m.duplicate_of_member_id IS NULL
              AND (cardinality($5::uuid[])=0 OR m.home_branch_id=ANY($5::uuid[]))
          ), scoped_attendance AS (
            SELECT a.member_id,s.starts_at FROM attendances a JOIN sessions s ON s.id=a.session_id
              JOIN scoped_members sm ON sm.user_id=a.member_id
             WHERE a.attendance_status='CONFIRMED_PASS' AND s.starts_at >= $1 AND s.starts_at < $2
                AND (cardinality($5::uuid[])=0 OR s.branch_id=ANY($5::uuid[]))
          ), scoped_weekly_attendance AS (
            SELECT a.member_id FROM attendances a JOIN sessions s ON s.id=a.session_id
              JOIN scoped_members sm ON sm.user_id=a.member_id
             WHERE a.attendance_status='CONFIRMED_PASS' AND s.starts_at >= $3 AND s.starts_at < $4
               AND (cardinality($5::uuid[])=0 OR s.branch_id=ANY($5::uuid[]))
         ), expired_packages AS (
           SELECT ms.id, ms.streak_weeks_at_completion FROM memberships ms
            WHERE ms.status <> 'CANCELLED'
              AND (cardinality($5::uuid[])=0 OR ms.branch_id=ANY($5::uuid[]))
              AND COALESCE(ms.completed_at, (ms.end_date + 1)::timestamp AT TIME ZONE 'Asia/Ho_Chi_Minh') >= $1
              AND COALESCE(ms.completed_at, (ms.end_date + 1)::timestamp AT TIME ZONE 'Asia/Ho_Chi_Minh') < $2
              AND COALESCE(ms.completed_at, (ms.end_date + 1)::timestamp AT TIME ZONE 'Asia/Ho_Chi_Minh') <= $4
              AND NOT (ms.status='COMPLETED' AND ms.completed_at IS NULL)
         ), scoped_points AS (
           SELECT pt.* FROM point_transactions pt JOIN members m ON m.user_id=pt.member_id
             LEFT JOIN attendances pa ON pa.id=pt.attendance_id
             LEFT JOIN sessions ps ON ps.id=pa.session_id
             LEFT JOIN redemptions pr ON pr.id=pt.redemption_id
             LEFT JOIN memberships pm ON pm.id=pt.membership_id
             WHERE pt.status='POSTED' AND pt.occurred_at >= $1 AND pt.occurred_at < $2
               AND m.status='ACTIVE' AND m.duplicate_of_member_id IS NULL
               AND (cardinality($5::uuid[])=0 OR COALESCE(ps.branch_id,pr.pickup_branch_id,pm.branch_id,m.home_branch_id)=ANY($5::uuid[]))
         )
         SELECT
           (SELECT count(*)::int FROM scoped_members) AS active_members,
            (SELECT count(DISTINCT member_id)::int FROM scoped_attendance) AS attended_members,
            (SELECT count(*)::int FROM scoped_attendance) AS attendance_count,
           (SELECT count(DISTINCT member_id)::int FROM scoped_weekly_attendance) AS weekly_active_members,
           (SELECT count(*)::int FROM challenge_participations p JOIN members m ON m.user_id=p.member_id
              WHERE p.status='REWARDED' AND p.joined_at >= $1 AND p.joined_at < $2
                 AND m.duplicate_of_member_id IS NULL AND (cardinality($5::uuid[])=0 OR m.home_branch_id=ANY($5::uuid[]))) AS challenge_completed,
           (SELECT count(*)::int FROM challenge_participations p JOIN members m ON m.user_id=p.member_id
              WHERE p.joined_at >= $1 AND p.joined_at < $2
                 AND m.duplicate_of_member_id IS NULL AND (cardinality($5::uuid[])=0 OR m.home_branch_id=ANY($5::uuid[]))) AS challenge_participants,
            (SELECT count(*)::int FROM (SELECT member_id FROM scoped_weekly_attendance GROUP BY member_id HAVING count(*) >= 3) goals) AS weekly_goal_members,
            (SELECT count(*)::int FROM members m JOIN scoped_members sm ON sm.user_id=m.user_id WHERE m.current_streak_weeks >= 4) AS streak_4_members,
            (SELECT count(*)::int FROM members m JOIN scoped_members sm ON sm.user_id=m.user_id WHERE m.current_streak_weeks >= 8) AS streak_8_members,
            (SELECT count(*)::int FROM members m JOIN scoped_members sm ON sm.user_id=m.user_id WHERE m.current_streak_weeks >= 12) AS streak_12_members,
           (SELECT COALESCE(sum(marks_amount) FILTER (WHERE marks_amount > 0),0)::int FROM scoped_points) AS marks_issued,
           (SELECT COALESCE(-sum(marks_amount) FILTER (WHERE source='ARMORY_REDEEM'),0)::int FROM scoped_points) AS marks_redeemed,
            (SELECT COALESCE(sum(m.marks_balance),0)::int FROM members m JOIN scoped_members sm ON sm.user_id=m.user_id) AS marks_circulating,
             (SELECT CASE WHEN count(*)=0 THEN '0' ELSE sum(d.cost_vnd_snapshot)::text END FROM redemptions d WHERE d.status='DELIVERED' AND d.decided_at >= $1 AND d.decided_at < $2 AND (cardinality($5::uuid[])=0 OR d.pickup_branch_id=ANY($5::uuid[]))) AS gift_cost_vnd,
             (SELECT count(*)::int FROM redemptions d WHERE d.status='DELIVERED' AND d.cost_vnd_snapshot IS NULL AND d.decided_at >= $1 AND d.decided_at < $2 AND (cardinality($5::uuid[])=0 OR d.pickup_branch_id=ANY($5::uuid[]))) AS gift_cost_unknown_count,
           (SELECT count(*)::int FROM expired_packages old WHERE EXISTS (SELECT 1 FROM memberships next WHERE next.previous_membership_id=old.id AND next.status <> 'CANCELLED')) AS renewals_completed,
            (SELECT count(*)::int FROM expired_packages) AS renewal_requests,
            (SELECT count(*)::int FROM expired_packages old WHERE old.streak_weeks_at_completion > 0) AS with_streak_total,
            (SELECT count(*)::int FROM expired_packages old WHERE old.streak_weeks_at_completion > 0 AND EXISTS (SELECT 1 FROM memberships next WHERE next.previous_membership_id=old.id AND next.status <> 'CANCELLED')) AS with_streak_renewed,
            (SELECT count(*)::int FROM expired_packages old WHERE old.streak_weeks_at_completion = 0) AS without_streak_total,
            (SELECT count(*)::int FROM expired_packages old WHERE old.streak_weeks_at_completion = 0 AND EXISTS (SELECT 1 FROM memberships next WHERE next.previous_membership_id=old.id AND next.status <> 'CANCELLED')) AS without_streak_renewed,
            (SELECT count(*)::int FROM expired_packages old WHERE old.streak_weeks_at_completion IS NULL) AS unknown_streak_total,
            (SELECT count(*)::int FROM memberships ms WHERE ms.status='COMPLETED' AND ms.completed_at IS NULL AND (cardinality($5::uuid[])=0 OR ms.branch_id=ANY($5::uuid[]))) AS unknown_completion_count,
            (SELECT count(DISTINCT comeback.member_id)::int
               FROM scoped_attendance comeback
              WHERE EXISTS (
                SELECT 1 FROM attendances earlier
                  JOIN sessions earlier_session ON earlier_session.id=earlier.session_id
                 WHERE earlier.member_id=comeback.member_id
                   AND earlier.attendance_status='CONFIRMED_PASS'
                   AND earlier_session.starts_at <= comeback.starts_at - interval '14 days'
              )
                AND NOT EXISTS (
                  SELECT 1 FROM attendances recent
                    JOIN sessions recent_session ON recent_session.id=recent.session_id
                   WHERE recent.member_id=comeback.member_id
                     AND recent.attendance_status='CONFIRMED_PASS'
                     AND recent_session.starts_at > comeback.starts_at - interval '14 days'
                     AND recent_session.starts_at < comeback.starts_at
                )) AS comebacks,
             (SELECT count(*)::int FROM redemptions WHERE status IN ('PENDING_PICKUP','READY_PICKUP') AND (cardinality($5::uuid[])=0 OR pickup_branch_id=ANY($5::uuid[]))) AS pending_redemptions,
             (SELECT count(*)::int FROM renewal_requests rr LEFT JOIN memberships ms ON ms.id=rr.current_membership_id WHERE rr.status='PENDING' AND (cardinality($5::uuid[])=0 OR ms.branch_id=ANY($5::uuid[]))) AS pending_renewals,
             (SELECT count(*)::int FROM redemptions WHERE status='DELIVERED' AND decided_at >= $1 AND decided_at < $2 AND (cardinality($5::uuid[])=0 OR pickup_branch_id=ANY($5::uuid[]))) AS delivered_redemptions,
            (SELECT COALESCE(sum(stock),0)::int FROM rewards WHERE is_active) AS total_stock,
            (SELECT count(*)::int FROM rewards WHERE is_active AND stock=0) AS out_of_stock_rewards`,
        params,
      ),
      sql.many<{ rankOrder: number; rankName: string; memberCount: number }>(
        `SELECT r.rank_order,r.name_vi AS rank_name,count(m.user_id)::int AS member_count
           FROM ranks r LEFT JOIN members m ON m.current_rank_id=r.id AND m.status='ACTIVE' AND m.duplicate_of_member_id IS NULL
              AND (cardinality($1::uuid[])=0 OR m.home_branch_id=ANY($1::uuid[]))
          GROUP BY r.id,r.rank_order,r.name_vi ORDER BY r.rank_order`,
        [branches],
      ),
      this.riskMembers(scope),
      sql.many<{ rewardName: string; status: string; count: number }>(
        `SELECT r.name AS reward_name,d.status,count(*)::int FROM redemptions d JOIN rewards r ON r.id=d.reward_id
          WHERE d.requested_at >= $1 AND d.requested_at < $2 AND (cardinality($3::uuid[])=0 OR d.pickup_branch_id=ANY($3::uuid[]))
          GROUP BY r.name,d.status ORDER BY count(*) DESC,r.name LIMIT 8`,
        [scope.from, scope.to, branches],
      ),
      sql.many<{ day: string; attendanceCount: number; uniqueMembers: number; eligibleMembers: number; eligibleAttended: number; hasPastSessions: boolean }>(
        `WITH eligible AS (
           SELECT m.user_id FROM members m
           WHERE m.status='ACTIVE' AND m.duplicate_of_member_id IS NULL
             AND ($4::uuid IS NOT NULL OR cardinality($3::uuid[])=0 OR m.home_branch_id=ANY($3::uuid[]))
             AND ($4::uuid IS NULL OR EXISTS (
               SELECT 1 FROM class_enrollments e JOIN classes c ON c.id=e.class_id
               WHERE e.member_id=m.user_id AND e.class_id=$4 AND e.status='ACTIVE'
                 AND e.start_date <= ($5::timestamptz AT TIME ZONE 'Asia/Ho_Chi_Minh')::date
                 AND (e.end_date IS NULL OR e.end_date >= ($5::timestamptz AT TIME ZONE 'Asia/Ho_Chi_Minh')::date)
                 AND (cardinality($3::uuid[])=0 OR c.branch_id=ANY($3::uuid[]))
             ))
         ), days AS (
           SELECT generate_series(
             ($1::timestamptz AT TIME ZONE 'Asia/Ho_Chi_Minh')::date,
             (($2::timestamptz AT TIME ZONE 'Asia/Ho_Chi_Minh')::date - 1),
             interval '1 day'
           )::date AS day
         )
         SELECT to_char(days.day, 'YYYY-MM-DD') AS day, count(a.id)::int AS attendance_count,
                count(DISTINCT a.member_id) FILTER (WHERE s.starts_at < $5 AND s.status <> 'CANCELLED')::int AS unique_members,
                (SELECT count(*)::int FROM eligible) AS eligible_members,
                count(DISTINCT eligible.user_id) FILTER (WHERE s.starts_at < $5 AND s.status <> 'CANCELLED')::int AS eligible_attended,
                COALESCE(bool_or(s.starts_at < $5 AND s.status <> 'CANCELLED'), false) AS has_past_sessions
           FROM days
           LEFT JOIN sessions s ON (s.starts_at AT TIME ZONE 'Asia/Ho_Chi_Minh')::date = days.day
              AND (cardinality($3::uuid[])=0 OR s.branch_id=ANY($3::uuid[])) AND ($4::uuid IS NULL OR s.class_id=$4)
            LEFT JOIN attendances a ON a.session_id = s.id AND a.attendance_status = 'CONFIRMED_PASS'
            LEFT JOIN eligible ON eligible.user_id=a.member_id
          GROUP BY days.day
          ORDER BY days.day`,
        [scope.chartFrom ?? scope.from, scope.chartTo ?? scope.to, branches, scope.classId ?? null, scope.now],
      ),
      sql.scalar<number>(`SELECT count(*)::int FROM (${this.riskMembersSql()}) risks`, [scope.now, branches]),
      sql.many<{ day: string; attendanceCount: number; uniqueMembers: number; eligibleMembers: number; eligibleAttended: number; hasPastSessions: boolean }>(
        `WITH eligible AS (
           SELECT m.user_id FROM members m
           WHERE m.status='ACTIVE' AND m.duplicate_of_member_id IS NULL
             AND ($4::uuid IS NOT NULL OR cardinality($3::uuid[])=0 OR m.home_branch_id=ANY($3::uuid[]))
             AND ($4::uuid IS NULL OR EXISTS (
               SELECT 1 FROM class_enrollments e JOIN classes c ON c.id=e.class_id
               WHERE e.member_id=m.user_id AND e.class_id=$4 AND e.status='ACTIVE'
                 AND e.start_date <= ($2::timestamptz AT TIME ZONE 'Asia/Ho_Chi_Minh')::date
                 AND (e.end_date IS NULL OR e.end_date >= ($2::timestamptz AT TIME ZONE 'Asia/Ho_Chi_Minh')::date)
                 AND (cardinality($3::uuid[])=0 OR c.branch_id=ANY($3::uuid[]))
             ))
         ), months AS (
           SELECT generate_series(date_trunc('year', $1::timestamptz AT TIME ZONE 'Asia/Ho_Chi_Minh'),
             date_trunc('year', $1::timestamptz AT TIME ZONE 'Asia/Ho_Chi_Minh') + interval '11 months',
             interval '1 month') AS month
         )
         SELECT to_char(months.month, 'YYYY-MM-DD') AS day, count(a.id)::int AS attendance_count,
                count(DISTINCT a.member_id) FILTER (WHERE s.starts_at < $2 AND s.status <> 'CANCELLED')::int AS unique_members,
                (SELECT count(*)::int FROM eligible) AS eligible_members,
                count(DISTINCT eligible.user_id) FILTER (WHERE s.starts_at < $2 AND s.status <> 'CANCELLED')::int AS eligible_attended,
                COALESCE(bool_or(s.starts_at < $2 AND s.status <> 'CANCELLED'), false) AS has_past_sessions
           FROM months
           LEFT JOIN sessions s ON date_trunc('month', s.starts_at AT TIME ZONE 'Asia/Ho_Chi_Minh') = months.month
             AND s.starts_at < $2 AND (cardinality($3::uuid[])=0 OR s.branch_id=ANY($3::uuid[])) AND ($4::uuid IS NULL OR s.class_id=$4)
            LEFT JOIN attendances a ON a.session_id=s.id AND a.attendance_status='CONFIRMED_PASS'
            LEFT JOIN eligible ON eligible.user_id=a.member_id
          GROUP BY months.month ORDER BY months.month`,
        [scope.chartFrom ?? scope.from, scope.now, branches, scope.classId ?? null],
      ),
      sql.many<{ classId: string; className: string; total: number; renewed: number }>(
        `WITH expired AS (
           SELECT ms.id,ms.member_id,ms.start_date,
             (COALESCE(ms.completed_at,(ms.end_date+1)::timestamp AT TIME ZONE 'Asia/Ho_Chi_Minh') AT TIME ZONE 'Asia/Ho_Chi_Minh')::date AS effective_day,
             EXISTS (SELECT 1 FROM memberships n WHERE n.previous_membership_id=ms.id AND n.status<>'CANCELLED') AS renewed
           FROM memberships ms WHERE ms.status<>'CANCELLED'
             AND (cardinality($4::uuid[])=0 OR ms.branch_id=ANY($4::uuid[]))
             AND COALESCE(ms.completed_at,(ms.end_date+1)::timestamp AT TIME ZONE 'Asia/Ho_Chi_Minh') >= $1
             AND COALESCE(ms.completed_at,(ms.end_date+1)::timestamp AT TIME ZONE 'Asia/Ho_Chi_Minh') < $2
             AND COALESCE(ms.completed_at,(ms.end_date+1)::timestamp AT TIME ZONE 'Asia/Ho_Chi_Minh') <= $3
             AND NOT (ms.status='COMPLETED' AND ms.completed_at IS NULL)
         ), attributed AS (
           SELECT e.member_id,ce.class_id,bool_or(e.renewed) AS renewed
           FROM expired e JOIN class_enrollments ce ON ce.membership_id=e.id AND ce.member_id=e.member_id
             AND ce.status<>'CANCELLED' AND ce.start_date<=e.effective_day
             AND (ce.end_date IS NULL OR ce.end_date>=e.start_date)
           GROUP BY e.member_id,ce.class_id
         ) SELECT c.id AS class_id,c.name AS class_name,count(*)::int AS total,
             count(*) FILTER (WHERE a.renewed)::int AS renewed
           FROM attributed a JOIN classes c ON c.id=a.class_id
          GROUP BY c.id,c.name ORDER BY c.name,c.id`,
        [scope.from, scope.to, scope.now, branches],
      ),
      sql.scalar<number>(
        `SELECT count(*)::int FROM memberships ms WHERE ms.status<>'CANCELLED'
           AND (cardinality($4::uuid[])=0 OR ms.branch_id=ANY($4::uuid[]))
           AND COALESCE(ms.completed_at,(ms.end_date+1)::timestamp AT TIME ZONE 'Asia/Ho_Chi_Minh') >= $1
           AND COALESCE(ms.completed_at,(ms.end_date+1)::timestamp AT TIME ZONE 'Asia/Ho_Chi_Minh') < $2
           AND COALESCE(ms.completed_at,(ms.end_date+1)::timestamp AT TIME ZONE 'Asia/Ho_Chi_Minh') <= $3
           AND NOT (ms.status='COMPLETED' AND ms.completed_at IS NULL)
           AND NOT EXISTS (SELECT 1 FROM class_enrollments ce WHERE ce.membership_id=ms.id AND ce.member_id=ms.member_id
             AND ce.status<>'CANCELLED' AND ce.start_date <= (COALESCE(ms.completed_at,(ms.end_date+1)::timestamp AT TIME ZONE 'Asia/Ho_Chi_Minh') AT TIME ZONE 'Asia/Ho_Chi_Minh')::date
             AND (ce.end_date IS NULL OR ce.end_date>=ms.start_date))`,
        [scope.from, scope.to, scope.now, branches],
      ),
    ]);
    return {
      overview: overview!,
      ranks,
      risks,
      redemptions,
      attendanceSeries,
      monthlyAttendanceSeries,
      riskCount: riskCount ?? 0,
      renewalClasses,
      renewalClassUnknown: renewalClassUnknown ?? 0,
    };
  }

  riskMembers(scope: DashboardScope): Promise<RiskMemberRow[]> {
    return sql.many<RiskMemberRow>(
      `SELECT m.user_id AS member_id,u.full_name,max(a.checkin_at) AS last_attendance_at,
              to_char(ms.end_date,'YYYY-MM-DD') AS membership_ends_at,
              ms.package_name AS membership_name,
              CASE WHEN ms.total_sessions IS NULL THEN NULL ELSE ms.total_sessions-ms.used_sessions END AS sessions_remaining
         FROM members m JOIN users u ON u.id=m.user_id
         LEFT JOIN attendances a ON a.member_id=m.user_id AND a.attendance_status='CONFIRMED_PASS'
         LEFT JOIN LATERAL (
           SELECT memberships.end_date,memberships.total_sessions,memberships.used_sessions,pt.name AS package_name FROM memberships JOIN package_types pt ON pt.id=memberships.package_type_id AND pt.tenant_id=memberships.tenant_id
            WHERE memberships.member_id=m.user_id AND memberships.status='ACTIVE' ORDER BY memberships.start_date DESC LIMIT 1
         ) ms ON true
         WHERE m.status='ACTIVE' AND m.duplicate_of_member_id IS NULL AND (cardinality($2::uuid[])=0 OR m.home_branch_id=ANY($2::uuid[]))
         GROUP BY m.user_id,u.full_name,ms.end_date,ms.total_sessions,ms.used_sessions,ms.package_name
        HAVING max(a.checkin_at) IS NULL OR max(a.checkin_at) < $1::timestamptz - interval '14 days'
            OR ms.end_date <= ($1::timestamptz AT TIME ZONE 'Asia/Ho_Chi_Minh')::date + 10
           OR (ms.total_sessions IS NOT NULL AND ms.total_sessions-ms.used_sessions <= 3)
        ORDER BY max(a.checkin_at) NULLS FIRST,ms.end_date NULLS LAST LIMIT 20`,
      [scope.now, scope.branchIds ?? (scope.branchId ? [scope.branchId] : [])],
    );
  }

  riskMember(memberId: string, scope: DashboardScope): Promise<RiskMemberRow | null> {
    return sql.one<RiskMemberRow>(`SELECT * FROM (${this.riskMembersSql()}) risks WHERE member_id=$3`, [
      scope.now,
      scope.branchIds ?? (scope.branchId ? [scope.branchId] : []),
      memberId,
    ]);
  }

  async riskMembersPage(scope: DashboardScope, query?: string, limit = 100, offset = 0) {
    const params = [
      scope.now,
      scope.branchIds ?? (scope.branchId ? [scope.branchId] : []),
      query?.trim() || null,
    ];
    const filtered = `FROM (${this.riskMembersSql()}) risks
      WHERE ($3::text IS NULL OR full_name ILIKE '%' || $3 || '%')`;
    const [items, total] = await Promise.all([
      sql.many<RiskMemberRow>(
        `SELECT * ${filtered} ORDER BY last_attendance_at NULLS FIRST, membership_ends_at NULLS LAST, full_name, member_id LIMIT $4 OFFSET $5`,
        [...params, limit, offset],
      ),
      sql.scalar<number>(`SELECT count(*)::int ${filtered}`, params),
    ]);
    return { items, total: total ?? 0 };
  }

  private riskMembersSql(): string {
    return `SELECT m.user_id AS member_id,u.full_name,max(a.checkin_at) AS last_attendance_at,
              to_char(ms.end_date,'YYYY-MM-DD') AS membership_ends_at,
              ms.package_name AS membership_name,
              CASE WHEN ms.total_sessions IS NULL THEN NULL ELSE ms.total_sessions-ms.used_sessions END AS sessions_remaining
         FROM members m JOIN users u ON u.id=m.user_id
         LEFT JOIN attendances a ON a.member_id=m.user_id AND a.attendance_status='CONFIRMED_PASS'
          LEFT JOIN LATERAL (SELECT memberships.end_date,memberships.total_sessions,memberships.used_sessions,pt.name AS package_name FROM memberships JOIN package_types pt ON pt.id=memberships.package_type_id AND pt.tenant_id=memberships.tenant_id WHERE memberships.member_id=m.user_id AND memberships.status='ACTIVE' ORDER BY memberships.start_date DESC LIMIT 1) ms ON true
         WHERE m.status='ACTIVE' AND m.duplicate_of_member_id IS NULL AND (cardinality($2::uuid[])=0 OR m.home_branch_id=ANY($2::uuid[]))
         GROUP BY m.user_id,u.full_name,ms.end_date,ms.total_sessions,ms.used_sessions,ms.package_name
       HAVING max(a.checkin_at) IS NULL OR max(a.checkin_at) < $1::timestamptz - interval '14 days'
           OR ms.end_date <= ($1::timestamptz AT TIME ZONE 'Asia/Ho_Chi_Minh')::date + 10
           OR (ms.total_sessions IS NOT NULL AND ms.total_sessions-ms.used_sessions <= 3)`;
  }
}
