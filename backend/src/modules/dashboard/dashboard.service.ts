import { badRequest, conflict, notFound } from '../../common/errors/app-error';
import { clock } from '../../common/utils/clock';
import {
  addDays,
  addMonthsToDate,
  localDate,
  monthStartOf,
  startOfLocalDay,
  weekStartOf,
} from '../../common/utils/time';
import type { AuditService } from '../audit/audit.service';
import type { NotifierPort } from '../notifications/notification.service';
import type { DashboardRepository } from './dashboard.repository';

export class DashboardService {
  constructor(
    private readonly repo: DashboardRepository,
    private readonly audit: AuditService,
    private readonly notifications: NotifierPort,
  ) {}

  async summary(period: 'DAY' | 'WEEK' | 'MONTH', branchId?: string, date?: string, classId?: string, branchIds?: string[], chartMonth?: string) {
    const now = clock.now();
    const today = localDate(now);
    const selected = date ?? today;
    if (selected > today)
      throw badRequest('Không thể xem báo cáo trong tương lai.', undefined, 'DASHBOARD_FUTURE_DATE');
    if (chartMonth && `${chartMonth}-01` > today)
      throw badRequest('Không thể xem biểu đồ trong tương lai.', undefined, 'DASHBOARD_FUTURE_DATE');
    const fromDate =
      period === 'DAY' ? selected : period === 'WEEK' ? weekStartOf(selected) : monthStartOf(selected);
    const endDate =
      period === 'DAY'
        ? addDays(fromDate, 1)
        : period === 'WEEK'
          ? addDays(fromDate, 7)
          : addMonthsToDate(fromDate, 1);
    const weekDate = weekStartOf(today);
    const from = startOfLocalDay(fromDate);
    const to = startOfLocalDay(endDate > addDays(today, 1) ? addDays(today, 1) : endDate);
    const chartDate = chartMonth ? `${chartMonth}-01` : monthStartOf(selected);
    const chartEnd = addMonthsToDate(chartDate, 1);
    const result = await this.repo.summary({
      from,
      to,
      weekFrom: startOfLocalDay(weekDate),
      now,
      branchId: branchId ?? null,
      branchIds: branchIds ?? (branchId ? [branchId] : []),
      classId: classId ?? null,
      chartFrom: startOfLocalDay(chartDate),
      chartTo: startOfLocalDay(chartEnd > addDays(today, 1) ? addDays(today, 1) : chartEnd),
    });
    const active = result.overview.activeMembers || 0;
    const percent = (n: number, denominator: number) =>
      denominator ? Math.round((n / denominator) * 100) : 0;
    return {
      period,
      from,
      to,
      activity: {
        activeMembers: active,
        attendedMembers: result.overview.attendedMembers,
        attendanceRate: percent(result.overview.attendedMembers, active),
        weeklyActiveRate: percent(result.overview.weeklyActiveMembers, active),
        averageSessionsPerMember: active ? Number((result.overview.attendanceCount / active).toFixed(1)) : 0,
        attendanceSeries: result.attendanceSeries,
        monthlyAttendanceSeries: result.monthlyAttendanceSeries,
      },
      weeklyGoal: {
        membersAtGoal: result.overview.weeklyGoalMembers,
        hitRate: percent(result.overview.weeklyGoalMembers, active),
        streakRetention: {
          weeks4: percent(result.overview.streak4Members, active),
          weeks8: percent(result.overview.streak8Members, active),
          weeks12: percent(result.overview.streak12Members, active),
        },
      },
      challenges: {
        completed: result.overview.challengeCompleted,
        participants: result.overview.challengeParticipants,
        completionRate: percent(result.overview.challengeCompleted, result.overview.challengeParticipants),
      },
      rankDistribution: result.ranks,
      marks: {
        issued: result.overview.marksIssued,
        redeemed: result.overview.marksRedeemed,
        circulating: result.overview.marksCirculating,
        giftCostVnd: result.overview.giftCostVnd,
        giftCostUnknownCount: result.overview.giftCostUnknownCount,
      },
      retention: {
        renewalsCompleted: result.overview.renewalsCompleted,
        renewalRequests: result.overview.renewalRequests,
        renewalRate: percent(result.overview.renewalsCompleted, result.overview.renewalRequests),
        unknownCompletionCount: result.overview.unknownCompletionCount,
        byClass: (result.renewalClasses ?? []).map((item) => ({ ...item, rate: percent(item.renewed, item.total) })),
        classUnknownPackages: result.renewalClassUnknown ?? 0,
        streakGroups: {
          withStreak: { total: result.overview.withStreakTotal, renewed: result.overview.withStreakRenewed, rate: result.overview.withStreakTotal ? percent(result.overview.withStreakRenewed, result.overview.withStreakTotal) : null },
          withoutStreak: { total: result.overview.withoutStreakTotal, renewed: result.overview.withoutStreakRenewed, rate: result.overview.withoutStreakTotal ? percent(result.overview.withoutStreakRenewed, result.overview.withoutStreakTotal) : null },
          unknown: result.overview.unknownStreakTotal,
        },
        comebackMembers: result.overview.comebacks,
      },
      risks: result.risks.map((r) => ({ ...r, reasons: this.riskReasons(r, now) })),
      riskCount: result.riskCount,
      pendingRenewals: result.overview.pendingRenewals,
      armory: {
        pendingRedemptions: result.overview.pendingRedemptions,
        deliveredRedemptions: result.overview.deliveredRedemptions,
        totalStock: result.overview.totalStock,
        outOfStockRewards: result.overview.outOfStockRewards,
        history: result.redemptions,
      },
    };
  }

  async remindRiskMember(memberId: string, actorId: string, branchId?: string, branchIds?: string[]) {
    const now = clock.now();
    const member = await this.repo.riskMember(memberId, {
      from: now,
      to: now,
      weekFrom: now,
      now,
      branchId: branchId ?? null,
      branchIds: branchIds ?? (branchId ? [branchId] : []),
    });
    if (!member) throw notFound('Học viên có nguy cơ');
    const sent = await this.notifications.notifyMember({
      userId: memberId,
      event: 'DASHBOARD_RISK_REMINDER',
      title: 'HVP NHỚ BẠN',
      body: `${member.fullName.split(' ').at(-1) ?? 'Bạn'} ơi, lâu rồi chưa thấy bạn ở phòng tập. Quay lại một buổi nhẹ nhàng nhé — streak và điểm của bạn vẫn đang chờ.`,
      dedupeKey: `dashboard-risk-reminder:${memberId}:${localDate(now)}`,
    });
    if (!sent) throw conflict('Học viên này đã được nhắc hôm nay.', 'DASHBOARD_REMINDER_ALREADY_SENT');
    await this.audit.record({
      actorId,
      action: 'DASHBOARD_RISK_REMINDER_SENT',
      entityType: 'MEMBER',
      entityId: memberId,
      after: { branchId: branchId ?? null, branchIds: branchIds ?? null },
      reason: 'Nhắc học viên có nguy cơ không gia hạn',
    });
    return { sent: true };
  }

  async riskMembers(query?: string, branchId?: string, limit = 100, offset = 0, branchIds?: string[]) {
    const now = clock.now();
    const members = await this.repo.riskMembersPage(
      { from: now, to: now, weekFrom: now, now, branchId: branchId ?? null, branchIds: branchIds ?? (branchId ? [branchId] : []) },
      query,
      limit,
      offset,
    );
    return { items: members.items.map((member) => ({ ...member, reasons: this.riskReasons(member, now) })), total: members.total };
  }

  private riskReasons(
    member: {
      lastAttendanceAt: Date | null;
      membershipEndsAt: string | null;
      sessionsRemaining: number | null;
    },
    now: Date,
  ): string[] {
    const reasons: string[] = [];
    if (!member.lastAttendanceAt || member.lastAttendanceAt.getTime() < now.getTime() - 14 * 86_400_000)
      reasons.push('Vắng tập từ 14 ngày');
    if (member.membershipEndsAt && member.membershipEndsAt <= addDays(localDate(now), 10))
      reasons.push('Gói sắp hết hạn');
    if (member.sessionsRemaining !== null && member.sessionsRemaining <= 3)
      reasons.push(`Còn ${member.sessionsRemaining} buổi`);
    return reasons;
  }
}
