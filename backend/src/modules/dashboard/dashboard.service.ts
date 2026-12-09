import { conflict, notFound } from '../../common/errors/app-error';
import { clock } from '../../common/utils/clock';
import { addDays, localDate, monthStartOf, startOfLocalDay, weekStartOf } from '../../common/utils/time';
import type { AuditService } from '../audit/audit.service';
import type { NotifierPort } from '../notifications/notification.service';
import type { DashboardRepository } from './dashboard.repository';

export class DashboardService {
  constructor(
    private readonly repo: DashboardRepository,
    private readonly audit: AuditService,
    private readonly notifications: NotifierPort,
  ) {}

  async summary(period: 'WEEK' | 'MONTH', branchId?: string) {
    const now = clock.now();
    const today = localDate(now);
    const fromDate = period === 'WEEK' ? weekStartOf(today) : monthStartOf(today);
    const weekDate = weekStartOf(today);
    const from = startOfLocalDay(fromDate);
    const to = startOfLocalDay(addDays(today, 1));
    const result = await this.repo.summary({
      from,
      to,
      weekFrom: startOfLocalDay(weekDate),
      now,
      branchId: branchId ?? null,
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
      },
      retention: {
        renewalsCompleted: result.overview.renewalsCompleted,
        renewalRequests: result.overview.renewalRequests,
        renewalRate: percent(result.overview.renewalsCompleted, result.overview.renewalRequests),
        comebackMembers: result.overview.comebacks,
      },
      risks: result.risks.map((r) => ({ ...r, reasons: this.riskReasons(r, now) })),
      armory: {
        pendingRedemptions: result.overview.pendingRedemptions,
        deliveredRedemptions: result.overview.deliveredRedemptions,
        totalStock: result.overview.totalStock,
        outOfStockRewards: result.overview.outOfStockRewards,
        history: result.redemptions,
      },
    };
  }

  async remindRiskMember(memberId: string, actorId: string, branchId?: string) {
    const now = clock.now();
    const member = await this.repo.riskMember(memberId, {
      from: now,
      to: now,
      weekFrom: now,
      now,
      branchId: branchId ?? null,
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
      after: { branchId: branchId ?? null },
      reason: 'Nhắc học viên có nguy cơ không gia hạn',
    });
    return { sent: true };
  }

  async riskMembers(query?: string, branchId?: string) {
    const now = clock.now();
    const members = await this.repo.riskMembersPage(
      { from: now, to: now, weekFrom: now, now, branchId: branchId ?? null },
      query,
    );
    return members.map((member) => ({ ...member, reasons: this.riskReasons(member, now) }));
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
    if (member.membershipEndsAt) reasons.push('Gói sắp hết hạn');
    if (member.sessionsRemaining !== null && member.sessionsRemaining <= 3)
      reasons.push(`Còn ${member.sessionsRemaining} buổi`);
    return reasons;
  }
}
