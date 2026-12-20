import { env } from '../../config/env';
import { sql } from '../../db/sql';

export interface HomeSummaryRow {
  fullName: string;
  dpBalance: number;
  marksBalance: number;
  rankCode: string | null;
  rankName: string | null;
  rankOrder: number | null;
  rankThreshold: number | null;
  nextRankName: string | null;
  nextRankThreshold: number | null;
  currentStreakWeeks: number;
  longestStreakWeeks: number;
}

export interface HomeSessionRow {
  id: string;
  title: string | null;
  sessionType: string;
  startsAt: Date;
  endsAt: Date;
  branchName: string;
  coachName: string;
  attendanceStatus: string | null;
}

export interface HomeChallengeRow {
  id: string;
  title: string;
  description: string | null;
  target: number;
  rewardDp: number;
  rewardMarks: number;
  endsAt: Date;
  participationId: string | null;
  participationStatus: string | null;
  progressValue: number | null;
}

export class HomeRepository {
  summary(memberId: string): Promise<HomeSummaryRow | null> {
    return sql.one<HomeSummaryRow>(
      `SELECT u.full_name,m.dp_balance,m.marks_balance,m.current_streak_weeks,m.longest_streak_weeks,
              r.code AS rank_code,r.name_vi AS rank_name,r.rank_order,r.dp_threshold AS rank_threshold,
              nr.name_vi AS next_rank_name,nr.dp_threshold AS next_rank_threshold
         FROM members m JOIN users u ON u.id=m.user_id
         LEFT JOIN ranks r ON r.id=m.current_rank_id
         LEFT JOIN LATERAL (
           SELECT name_vi,dp_threshold FROM ranks
            WHERE rank_order > COALESCE(r.rank_order, -1) ORDER BY rank_order LIMIT 1
         ) nr ON true
        WHERE m.user_id=$1`,
      [memberId],
    );
  }

  nextSession(memberId: string, now: Date): Promise<HomeSessionRow | null> {
    return sql.one<HomeSessionRow>(
      `SELECT s.id,s.title,s.session_type_code AS session_type,s.starts_at,s.ends_at,b.name AS branch_name,
              u.full_name AS coach_name,a.attendance_status
         FROM sessions s JOIN branches b ON b.id=s.branch_id JOIN users u ON u.id=s.coach_id
         LEFT JOIN attendances a ON a.session_id=s.id AND a.member_id=$1
        WHERE s.starts_at >= $2 AND s.status='SCHEDULED'
          AND (a.id IS NOT NULL OR EXISTS (
            SELECT 1 FROM class_enrollments e WHERE e.class_id=s.class_id AND e.member_id=$1
             AND e.status <> 'CANCELLED' AND (s.starts_at AT TIME ZONE $3)::date >= e.start_date
             AND (e.end_date IS NULL OR (s.starts_at AT TIME ZONE $3)::date <= e.end_date)
          ))
        ORDER BY s.starts_at,s.id LIMIT 1`,
      [memberId, now, env.APP_TIMEZONE],
    );
  }

  openChallenges(memberId: string, now: Date): Promise<HomeChallengeRow[]> {
    return sql.many<HomeChallengeRow>(
      `SELECT c.id,c.title,c.description,c.target,c.reward_dp,c.reward_marks,c.ends_at,
              p.id AS participation_id,p.status AS participation_status,p.progress_value
         FROM challenges c LEFT JOIN challenge_participations p
           ON p.challenge_id=c.id AND p.member_id=$1 AND p.tenant_id=c.tenant_id
        WHERE c.status='OPEN' AND c.starts_at <= $2 AND c.ends_at > $2
         ORDER BY CASE WHEN p.status = 'JOINED' THEN 0 WHEN p.id IS NULL THEN 1 ELSE 2 END,
                  c.created_at DESC,c.id DESC LIMIT 3`,
      [memberId, now],
    );
  }
}
