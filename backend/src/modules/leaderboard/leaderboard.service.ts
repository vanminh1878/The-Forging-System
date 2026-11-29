import { AppError } from '../../common/errors/app-error';
import { clock } from '../../common/utils/clock';
import { zonedParts } from '../../common/utils/time';
import type { LeaderboardRepository, SeasonDetailRow, WinnerRow } from './leaderboard.repository';
import { DEFAULT_TOP, inBoardOrder, rankByDp, withinTop } from './leaderboard.rules';
import type { SeasonPrizes } from './leaderboard.rules';

export interface LeaderboardEntry {
  position: number;
  memberId: string;
  fullName: string;
  avatarUrl: string | null;
  rank: { code: string; name: string } | null;
  dpTotal: number;
  isMe: boolean;
}

export interface YearlyLeaderboard {
  season: { year: number; startsAt: Date; endsAt: Date; status: string };
  /** Positions the board was cut at; a tie on the last one keeps every tied member. */
  top: number;
  /** How many members have DP this season (the whole board, not just the top). */
  totalRanked: number;
  items: LeaderboardEntry[];
  /** The viewer's own place, also when it is outside the top. Null for staff and unranked members. */
  me: { position: number; dpTotal: number } | null;
}

export interface SeasonSummary {
  year: number;
  startsAt: Date;
  endsAt: Date;
  status: string;
  closedAt: Date | null;
  prizes: SeasonPrizes;
}

export interface WinnerEntry {
  position: number;
  memberId: string;
  fullName: string;
  avatarUrl: string | null;
  dpTotal: number;
  prize: string | null;
  isMe: boolean;
}

export interface SeasonResults {
  season: SeasonSummary;
  items: WinnerEntry[];
  /** The viewer's own prize and whether they received it. Null for staff and members who did not win. */
  me: {
    position: number;
    dpTotal: number;
    prize: string | null;
    prizeStatus: WinnerRow['prizeStatus'];
  } | null;
}

const toSummary = (s: SeasonDetailRow): SeasonSummary => ({
  year: s.seasonYear,
  startsAt: s.startsAt,
  endsAt: s.endsAt,
  status: s.status,
  closedAt: s.closedAt,
  prizes: { top1: s.prizeTop1, top2: s.prizeTop2, top3: s.prizeTop3, top10: s.prizeTop10 },
});

export class LeaderboardService {
  constructor(private readonly repo: LeaderboardRepository) {}

  /** Seasons members can look at, newest first. A season prepared ahead (UPCOMING) stays hidden. */
  async seasons(): Promise<SeasonSummary[]> {
    return (await this.repo.seasonDetails()).filter((s) => s.status !== 'UPCOMING').map(toSummary);
  }

  /**
   * The stored winners of a season (empty until it is closed). Contact details and handover notes
   * stay with the admins; a prize's status is shown only to its winner.
   */
  async results(year: number, viewerId: string | null = null): Promise<SeasonResults> {
    const [season] = await this.repo.seasonDetails(year);
    if (!season || season.status === 'UPCOMING') {
      throw new AppError(404, 'LEADERBOARD_SEASON_NOT_FOUND', `Chưa có mùa giải năm ${year}`);
    }
    const rows = inBoardOrder(await this.repo.winners(season.id));
    const mine = viewerId ? rows.find((r) => r.memberId === viewerId) : undefined;
    return {
      season: toSummary(season),
      items: rows.map((r) => ({
        position: r.position,
        memberId: r.memberId,
        fullName: r.fullName,
        avatarUrl: r.avatarUrl,
        dpTotal: r.dpTotal,
        prize: r.prize,
        isMe: r.memberId === viewerId,
      })),
      me: mine
        ? { position: mine.position, dpTotal: mine.dpTotal, prize: mine.prize, prizeStatus: mine.prizeStatus }
        : null,
    };
  }

  /** Yearly DP board; `viewerId` is the member looking at it, or null for staff. */
  async yearly(year: number | undefined, top: number = DEFAULT_TOP, viewerId: string | null = null): Promise<YearlyLeaderboard> {
    const seasonYear = year ?? zonedParts(clock.now()).year;
    const season = await this.repo.findSeason(seasonYear);
    if (!season) {
      throw new AppError(404, 'LEADERBOARD_SEASON_NOT_FOUND', `Chưa có mùa giải năm ${seasonYear}`);
    }
    const view = { year: season.seasonYear, startsAt: season.startsAt, endsAt: season.endsAt, status: season.status };
    if (season.status === 'UPCOMING') return { season: view, top, totalRanked: 0, items: [], me: null };

    const ranked = rankByDp(await this.repo.yearlyDpTotals(season.startsAt, season.endsAt));
    const mine = viewerId ? ranked.find((r) => r.memberId === viewerId) : undefined;
    return {
      season: view,
      top,
      totalRanked: ranked.length,
      items: withinTop(ranked, top).map((r) => ({
        position: r.position,
        memberId: r.memberId,
        fullName: r.fullName,
        avatarUrl: r.avatarUrl,
        rank: r.rankCode ? { code: r.rankCode, name: r.rankName ?? r.rankCode } : null,
        dpTotal: r.dpTotal,
        isMe: r.memberId === viewerId,
      })),
      me: mine ? { position: mine.position, dpTotal: mine.dpTotal } : null,
    };
  }
}
