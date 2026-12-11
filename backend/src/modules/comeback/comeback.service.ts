import type { AttendanceConfirmedEvent } from '../../shared/events';
import { NotificationEvent } from '../notifications/notification.events';
import type { NotifierPort } from '../notifications/notification.service';
import type { PointsPort } from '../points/points.service';
import type { SettingsService } from '../settings/settings.service';
import type { ComebackRepository } from './comeback.repository';
import { comebackKey, gapDays, isComeback } from './comeback.rules';

/**
 * CMB-01..03: a learner who passes a session after an absence of at least `points.comeback_gap_days`
 * days gets `points.comeback_dp` once for that absence. Runs inside the transaction of the confirmation.
 */
export class ComebackService {
  constructor(
    private readonly repo: ComebackRepository,
    private readonly points: PointsPort,
    private readonly settings: SettingsService,
    private readonly notifier: NotifierPort,
  ) {}

  async onAttendanceConfirmed(event: AttendanceConfirmedEvent): Promise<void> {
    const [gapThreshold, bonusDp] = await Promise.all([
      this.settings.getNumber('points.comeback_gap_days'),
      this.settings.getNumber('points.comeback_dp'),
    ]);
    if (bonusDp <= 0) return;

    // A first session ever has no absence behind it. A session confirmed late pays nothing extra: it
    // shares its previous session with the later one, whose confirmation already used the key.
    const previous = await this.repo.previousPass(event.memberId, event.sessionDate);
    if (!previous) return;

    const days = gapDays(previous.completedOn, event.sessionDate);
    if (!isComeback(days, gapThreshold)) return;

    const key = comebackKey(previous.attendanceId);
    const { transaction, duplicate } = await this.points.award({
      memberId: event.memberId,
      source: 'COMEBACK',
      dp: bonusDp,
      note: `Quay lại tập sau ${days} ngày vắng`,
      by: null,
      idempotencyKey: key,
      attendanceId: event.attendanceId,
      membershipId: event.membershipId ?? undefined,
    });
    // After the monthly cap there may be nothing left to announce.
    if (duplicate || transaction.dpAmount <= 0) return;

    await this.notifier.notifyFromTemplate(
      event.memberId,
      NotificationEvent.COMEBACK_BONUS,
      { days, dp: transaction.dpAmount },
      { dedupeKey: key, payload: { attendanceId: event.attendanceId } },
    );
  }
}
