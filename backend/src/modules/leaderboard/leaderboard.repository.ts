import { db } from '../../db/database';
import { sql } from '../../db/sql';
import { EXCLUDED_SOURCES, RANKED_STATUSES } from './leaderboard.rules';
import type { SeasonPrizes } from './leaderboard.rules';

export interface SeasonRow {
  id: string;
  seasonYear: number;
  startsAt: Date;
  endsAt: Date;
  status: 'UPCOMING' | 'ACTIVE' | 'CLOSED';
}

export interface SeasonPrizeRow extends SeasonRow {
  prizeTop1: string | null;
  prizeTop2: string | null;
  prizeTop3: string | null;
  prizeTop10: string | null;
}

export interface SeasonDetailRow extends SeasonPrizeRow {
  closedAt: Date | null;
  winnersCount: number;
  pendingCount: number;
}

export interface WinnerRow {
  id: string;
  memberId: string;
  fullName: string;
  avatarUrl: string | null;
  phone: string | null;
  position: number;
  dpTotal: number;
  prize: string | null;
  prizeStatus: 'PENDING' | 'AWARDED' | 'CANCELLED';
  awardedAt: Date | null;
  awardedBy: string | null;
  awardedByName: string | null;
  note: string | null;
}

const WINNER_SELECT = `SELECT w.id, w.member_id, u.full_name, u.avatar_url, u.phone,
       w.rank_position AS position, w.dp_total, w.prize, w.prize_status,
       w.awarded_at, w.awarded_by, a.full_name AS awarded_by_name, w.note
  FROM leaderboard_season_winners w
  JOIN users u ON u.id = w.member_id
  LEFT JOIN users a ON a.id = w.awarded_by`;

export interface MemberYearlyDp {
  memberId: string;
  fullName: string;
  avatarUrl: string | null;
  rankCode: string | null;
  rankName: string | null;
  dpTotal: number;
}

export class LeaderboardRepository {
  findSeason(year: number): Promise<SeasonRow | null> {
    return sql.one<SeasonRow>(
      `SELECT id, season_year, starts_at, ends_at, status
         FROM leaderboard_seasons WHERE season_year = $1`,
      [year],
    );
  }

  /** Seasons with their prizes and winner counts, newest first; only `year` when given. */
  seasonDetails(year: number | null = null): Promise<SeasonDetailRow[]> {
    return sql.many<SeasonDetailRow>(
      `SELECT s.id, s.season_year, s.starts_at, s.ends_at, s.status, s.closed_at,
              s.prize_top1, s.prize_top2, s.prize_top3, s.prize_top10,
              COUNT(w.id)::int AS winners_count,
              COUNT(w.id) FILTER (WHERE w.prize_status = 'PENDING')::int AS pending_count
         FROM leaderboard_seasons s
         LEFT JOIN leaderboard_season_winners w ON w.season_id = s.id
        WHERE $1::int IS NULL OR s.season_year = $1::int
        GROUP BY s.id
        ORDER BY s.season_year DESC`,
      [year],
    );
  }

  /** The season row, locked until the transaction ends. */
  lockSeason(year: number): Promise<SeasonRow | null> {
    return sql.one<SeasonRow>(
      `SELECT id, season_year, starts_at, ends_at, status
         FROM leaderboard_seasons WHERE season_year = $1 FOR UPDATE`,
      [year],
    );
  }

  /** True when the season was inserted, false when that year already had one. */
  async insertSeasonIfMissing(
    year: number,
    startsAt: Date,
    endsAt: Date,
    status: 'UPCOMING' | 'ACTIVE',
  ): Promise<boolean> {
    const inserted = await sql.exec(
      `INSERT INTO leaderboard_seasons (tenant_id, season_year, starts_at, ends_at, status)
       VALUES ($1, $2, $3, $4, $5)
       ON CONFLICT (tenant_id, season_year) DO NOTHING`,
      [db.currentTenantId(), year, startsAt, endsAt, status],
    );
    return inserted === 1;
  }

  async updatePrizes(seasonId: string, prizes: SeasonPrizes): Promise<void> {
    await sql.exec(
      `UPDATE leaderboard_seasons
          SET prize_top1 = $2, prize_top2 = $3, prize_top3 = $4, prize_top10 = $5, updated_at = now()
        WHERE id = $1`,
      [seasonId, prizes.top1, prizes.top2, prizes.top3, prizes.top10],
    );
  }

  /** Seasons that ended by `now` and are still open, oldest first, locked until the transaction ends. */
  lockEndedSeasons(now: Date): Promise<SeasonPrizeRow[]> {
    return sql.many<SeasonPrizeRow>(
      `SELECT id, season_year, starts_at, ends_at, status, prize_top1, prize_top2, prize_top3, prize_top10
         FROM leaderboard_seasons
        WHERE status <> 'CLOSED' AND ends_at <= $1
        ORDER BY season_year
          FOR UPDATE`,
      [now],
    );
  }

  /** Stores a winner; a member who already has a row for the season is left as is. */
  async insertWinner(winner: {
    seasonId: string;
    memberId: string;
    position: number;
    dpTotal: number;
    prize: string | null;
  }): Promise<void> {
    await sql.exec(
      `INSERT INTO leaderboard_season_winners (tenant_id, season_id, member_id, rank_position, dp_total, prize)
       VALUES ($1, $2, $3, $4, $5, $6)
       ON CONFLICT (season_id, member_id) DO NOTHING`,
      [
        db.currentTenantId(),
        winner.seasonId,
        winner.memberId,
        winner.position,
        winner.dpTotal,
        winner.prize,
      ],
    );
  }

  async closeSeason(seasonId: string, closedAt: Date, closedBy: string | null): Promise<void> {
    await sql.exec(
      `UPDATE leaderboard_seasons
          SET status = 'CLOSED', closed_at = $2, closed_by = $3, updated_at = now()
        WHERE id = $1`,
      [seasonId, closedAt, closedBy],
    );
  }

  /** Starts a season that was prepared ahead; false when it is not UPCOMING. */
  async activateSeason(year: number): Promise<boolean> {
    const updated = await sql.exec(
      `UPDATE leaderboard_seasons SET status = 'ACTIVE', updated_at = now()
        WHERE season_year = $1 AND status = 'UPCOMING'`,
      [year],
    );
    return updated === 1;
  }

  /** The stored winners of a season, in no particular order. */
  winners(seasonId: string): Promise<WinnerRow[]> {
    return sql.many<WinnerRow>(`${WINNER_SELECT} WHERE w.season_id = $1`, [seasonId]);
  }

  winner(winnerId: string): Promise<WinnerRow | null> {
    return sql.one<WinnerRow>(`${WINNER_SELECT} WHERE w.id = $1`, [winnerId]);
  }

  /** The prize state of a winner, with the row locked until the transaction ends. */
  lockWinner(winnerId: string): Promise<{ prizeStatus: WinnerRow['prizeStatus'] } | null> {
    return sql.one(`SELECT prize_status FROM leaderboard_season_winners WHERE id = $1 FOR UPDATE`, [
      winnerId,
    ]);
  }

  async markAwarded(winnerId: string, by: string, at: Date, note: string): Promise<void> {
    await sql.exec(
      `UPDATE leaderboard_season_winners
          SET prize_status = 'AWARDED', awarded_by = $2, awarded_at = $3, note = $4, updated_at = now()
        WHERE id = $1`,
      [winnerId, by, at, note],
    );
  }

  /**
   * Net DP per ranked member over the season [startsAt, endsAt).
   *
   * A reversal counts in the season of the transaction it cancels, not the one it
   * was posted in, so a mistaken award nets to zero in its own year even when it
   * is corrected after New Year. `pt.occurred_at >= $1` is implied by that and
   * lets the covering index narrow the scan.
   */
  yearlyDpTotals(startsAt: Date, endsAt: Date): Promise<MemberYearlyDp[]> {
    return sql.many<MemberYearlyDp>(
      `WITH ledger AS (
         SELECT pt.member_id, pt.dp_amount
           FROM point_transactions pt
           LEFT JOIN point_transactions orig ON orig.id = pt.reversal_of_id
          WHERE pt.status = 'POSTED' AND pt.dp_amount <> 0
            AND pt.occurred_at >= $1
            AND COALESCE(orig.occurred_at, pt.occurred_at) >= $1
            AND COALESCE(orig.occurred_at, pt.occurred_at) < $2
            AND COALESCE(orig.source, pt.source) <> ALL($3::text[])
       )
       SELECT m.user_id AS member_id, u.full_name, u.avatar_url,
              r.code AS rank_code, COALESCE(r.name_vi, r.name_en) AS rank_name,
              SUM(l.dp_amount)::int AS dp_total
         FROM ledger l
         JOIN members m ON m.user_id = l.member_id AND m.status = ANY($4::text[]) AND m.duplicate_of_member_id IS NULL
         JOIN users u ON u.id = m.user_id
         LEFT JOIN ranks r ON r.id = m.current_rank_id
        GROUP BY m.user_id, u.full_name, u.avatar_url, r.code, r.name_vi, r.name_en
       HAVING SUM(l.dp_amount) > 0`,
      [startsAt, endsAt, [...EXCLUDED_SOURCES], [...RANKED_STATUSES]],
    );
  }
}
