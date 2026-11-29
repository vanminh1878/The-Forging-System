import { conflict, unprocessable } from '../../common/errors/app-error';
import { clock } from '../../common/utils/clock';
import { startOfLocalDay, zonedParts } from '../../common/utils/time';
import type { AuditService } from '../audit/audit.service';
import type { LeaderboardRepository, SeasonDetailRow } from './leaderboard.repository';
import { samePrizes, seasonBounds } from './leaderboard.rules';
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

const toConfig = (s: SeasonDetailRow): SeasonConfig => ({
  id: s.id,
  year: s.seasonYear,
  startsAt: s.startsAt,
  endsAt: s.endsAt,
  status: s.status,
  closedAt: s.closedAt,
  prizes: { top1: s.prizeTop1, top2: s.prizeTop2, top3: s.prizeTop3, top10: s.prizeTop10 },
  winnersCount: s.winnersCount,
  pendingCount: s.pendingCount,
});

/** Admin side of the yearly DP leaderboard: seasons and their prizes. */
export class LeaderboardSeasonService {
  constructor(
    private readonly repo: LeaderboardRepository,
    private readonly audit: AuditService,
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

  /** Creates the season of this year or next year; true only when this call inserted it. */
  private async createIfAllowed(year: number): Promise<boolean> {
    const current = zonedParts(clock.now()).year;
    if (year !== current && year !== current + 1) return false;
    const { startDate, endDate } = seasonBounds(year);
    return this.repo.insertSeasonIfMissing(
      year,
      startOfLocalDay(startDate),
      startOfLocalDay(endDate),
      year === current ? 'ACTIVE' : 'UPCOMING',
    );
  }

  private async detail(year: number): Promise<SeasonConfig> {
    const [season] = await this.repo.seasonDetails(year);
    return toConfig(season);
  }
}
