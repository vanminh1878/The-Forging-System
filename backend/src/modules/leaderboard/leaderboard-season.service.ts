import { AppError, conflict, unprocessable } from '../../common/errors/app-error';
import { clock } from '../../common/utils/clock';
import { startOfLocalDay, zonedParts } from '../../common/utils/time';
import type { AuditService } from '../audit/audit.service';
import { NotificationEvent } from '../notifications/notification.events';
import type { NotifierPort } from '../notifications/notification.service';
import type {
  LeaderboardRepository,
  SeasonDetailRow,
  SeasonPrizeRow,
  WinnerRow,
} from './leaderboard.repository';
import {
  inBoardOrder,
  PRIZE_PLACES,
  prizeFor,
  rankByDp,
  samePrizes,
  seasonBounds,
  withinTop,
} from './leaderboard.rules';
import type { SeasonPrizes } from './leaderboard.rules';

export interface SeasonConfig {
  id: string;
  year: number;
  startsAt: Date;
  endsAt: Date;
  status: SeasonDetailRow['status'];
  closedAt: Date | null;
  prizes: SeasonPrizes;
  winnersCount: number;
  /** Winners whose prize has not been handed over yet. */
  pendingCount: number;
}

/** What closing one season produced, kept for the notifications sent once every write is done. */
interface ClosedSeason {
  id: string;
  year: number;
  winners: { memberId: string; position: number; dpTotal: number; prize: string | null }[];
}

const UNANNOUNCED_PRIZE = 'sẽ được thông báo sau';

const prizesOf = (s: SeasonPrizeRow): SeasonPrizes => ({
  top1: s.prizeTop1,
  top2: s.prizeTop2,
  top3: s.prizeTop3,
  top10: s.prizeTop10,
});

const toConfig = (s: SeasonDetailRow): SeasonConfig => ({
  id: s.id,
  year: s.seasonYear,
  startsAt: s.startsAt,
  endsAt: s.endsAt,
  status: s.status,
  closedAt: s.closedAt,
  prizes: prizesOf(s),
  winnersCount: s.winnersCount,
  pendingCount: s.pendingCount,
});

/** Seasons of the yearly DP leaderboard: their prizes and their closing. */
export class LeaderboardSeasonService {
  constructor(
    private readonly repo: LeaderboardRepository,
    private readonly audit: AuditService,
    private readonly notifications: NotifierPort,
  ) {}

  /** Every season, newest first. */
  async list(): Promise<SeasonConfig[]> {
    return (await this.repo.seasonDetails()).map(toConfig);
  }

  /**
   * Sets the prizes of a season, creating it when this year or next year has none yet. The prizes
   * of a closed season are final. Saving the same prizes again changes and audits nothing.
   */
  async configure(year: number, prizes: SeasonPrizes, reason: string, by: string): Promise<SeasonConfig> {
    const created = await this.createIfAllowed(year);
    // Locked so that closing the season (the yearly job) cannot run between the check and the write.
    const season = await this.repo.lockSeason(year);
    if (!season) {
      const current = zonedParts(clock.now()).year;
      throw unprocessable(
        `Chỉ được tạo mùa giải năm ${current} hoặc ${current + 1}`,
        'LEADERBOARD_SEASON_YEAR_INVALID',
      );
    }
    if (season.status === 'CLOSED') {
      throw conflict('Mùa giải đã chốt, không sửa được phần thưởng', 'LEADERBOARD_SEASON_CLOSED');
    }
    const before = (await this.detail(year)).prizes;
    if (!created && samePrizes(before, prizes)) return this.detail(year);

    await this.repo.updatePrizes(season.id, prizes);
    await this.audit.record({
      actorId: by,
      action: 'LEADERBOARD_SEASON_CONFIG',
      entityType: 'LEADERBOARD_SEASON',
      entityId: season.id,
      before: created ? null : { year, prizes: before },
      after: { year, prizes },
      reason,
    });
    return this.detail(year);
  }

  /**
   * Closes every season that has ended (stores its winners, marks it CLOSED) and makes sure the
   * current year has an ACTIVE season. Safe to run any number of times; a late run catches up.
   */
  async closeEndedSeasons(now: Date = clock.now(), by: string | null = null): Promise<string[]> {
    const closed: ClosedSeason[] = [];
    for (const season of await this.repo.lockEndedSeasons(now)) {
      closed.push(await this.close(season, now, by));
    }
    const lines = closed.map((s) => `Chốt mùa giải ${s.year}: ${s.winners.length} người trúng thưởng.`);
    const year = zonedParts(now).year;
    const opened = await this.insertSeason(year, 'ACTIVE');
    if (opened || (await this.repo.activateSeason(year))) lines.push(`Mở mùa giải ${year}.`);
    // Last on purpose: a push is queued per notification, so nothing that can fail should follow.
    for (const season of closed) await this.announce(season);
    return lines.length > 0 ? lines : ['Không có mùa giải cần chốt.'];
  }

  /** Freezes the winners of one season; places tied on DP all win, even past ten rows. */
  private async close(season: SeasonPrizeRow, now: Date, by: string | null): Promise<ClosedSeason> {
    const ranked = rankByDp(await this.repo.yearlyDpTotals(season.startsAt, season.endsAt));
    const prizes = prizesOf(season);
    const winners = withinTop(ranked, PRIZE_PLACES).map((r) => ({
      memberId: r.memberId,
      position: r.position,
      dpTotal: r.dpTotal,
      prize: prizeFor(r.position, prizes),
    }));
    for (const winner of winners) await this.repo.insertWinner({ seasonId: season.id, ...winner });
    await this.repo.closeSeason(season.id, now, by);
    await this.audit.record({
      actorId: by,
      action: 'LEADERBOARD_SEASON_CLOSED',
      entityType: 'LEADERBOARD_SEASON',
      entityId: season.id,
      before: { year: season.seasonYear, status: season.status },
      after: { year: season.seasonYear, status: 'CLOSED', totalRanked: ranked.length, winners },
      reason: 'Chốt mùa giải cuối năm',
    });
    return { id: season.id, year: season.seasonYear, winners };
  }

  /** Tells every winner their place and prize, and the admins that prizes are waiting. */
  private async announce(season: ClosedSeason): Promise<void> {
    for (const w of season.winners) {
      await this.notifications.notifyFromTemplate(
        w.memberId,
        NotificationEvent.LEADERBOARD_TOP,
        { year: season.year, position: w.position, dp: w.dpTotal, prize: w.prize ?? UNANNOUNCED_PRIZE },
        { dedupeKey: `LEADERBOARD_TOP:${season.id}:${w.memberId}`, payload: { seasonYear: season.year } },
      );
    }
    const unannounced = season.winners.filter((w) => w.prize === null).length;
    const summary =
      season.winners.length === 0
        ? 'Không có học viên nào có DP trong mùa.'
        : `${season.winners.length} học viên trúng thưởng.` +
          (unannounced > 0 ? ` ${unannounced} người chưa có phần thưởng được cấu hình.` : '');
    await this.notifications.notifyStaff(
      'ADMIN',
      NotificationEvent.LEADERBOARD_CLOSED,
      `Đã chốt bảng xếp hạng ${season.year}`,
      summary,
    );
  }

  /** The stored winners of a season; empty until it is closed. */
  async winners(year: number): Promise<{ season: SeasonConfig; items: WinnerRow[] }> {
    const [season] = await this.repo.seasonDetails(year);
    if (!season) {
      throw new AppError(404, 'LEADERBOARD_SEASON_NOT_FOUND', `Chưa có mùa giải năm ${year}`);
    }
    return { season: toConfig(season), items: inBoardOrder(await this.repo.winners(season.id)) };
  }

  /**
   * Records that a prize was handed over. Repeating the call returns the winner unchanged, keeping
   * who handed it over and when the first time.
   */
  async award(winnerId: string, note: string, by: string): Promise<WinnerRow> {
    const current = await this.repo.lockWinner(winnerId);
    if (!current) {
      throw new AppError(404, 'LEADERBOARD_WINNER_NOT_FOUND', 'Không tìm thấy người trúng thưởng');
    }
    if (current.prizeStatus === 'CANCELLED') {
      throw conflict('Phần thưởng này đã bị hủy', 'LEADERBOARD_PRIZE_CANCELLED');
    }
    if (current.prizeStatus === 'PENDING') {
      await this.repo.markAwarded(winnerId, by, clock.now(), note);
      const after = (await this.repo.winner(winnerId)) as WinnerRow;
      await this.audit.record({
        actorId: by,
        action: 'LEADERBOARD_PRIZE_AWARDED',
        entityType: 'LEADERBOARD_WINNER',
        entityId: winnerId,
        before: { prizeStatus: current.prizeStatus },
        after: {
          prizeStatus: after.prizeStatus,
          memberId: after.memberId,
          position: after.position,
          prize: after.prize,
          awardedAt: after.awardedAt,
        },
        reason: note,
      });
      return after;
    }
    return (await this.repo.winner(winnerId)) as WinnerRow;
  }

  /** Creates the season of this year or next year; true only when this call inserted it. */
  private async createIfAllowed(year: number): Promise<boolean> {
    const current = zonedParts(clock.now()).year;
    if (year !== current && year !== current + 1) return false;
    return this.insertSeason(year, year === current ? 'ACTIVE' : 'UPCOMING');
  }

  /** Inserts the season of `year` on its local calendar bounds, unless that year already has one. */
  private insertSeason(year: number, status: 'UPCOMING' | 'ACTIVE'): Promise<boolean> {
    const { startDate, endDate } = seasonBounds(year);
    return this.repo.insertSeasonIfMissing(
      year,
      startOfLocalDay(startDate),
      startOfLocalDay(endDate),
      status,
    );
  }

  private async detail(year: number): Promise<SeasonConfig> {
    const [season] = await this.repo.seasonDetails(year);
    return toConfig(season);
  }
}
