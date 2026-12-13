import { afterEach, describe, expect, it, vi } from 'vitest';

import { fixedClock, resetClock, setClock } from '../../src/common/utils/clock';
import type { AuditService } from '../../src/modules/audit/audit.service';
import type { DashboardRepository } from '../../src/modules/dashboard/dashboard.repository';
import { DashboardService } from '../../src/modules/dashboard/dashboard.service';
import type { NotifierPort } from '../../src/modules/notifications/notification.service';

describe('dashboard risk reasons', () => {
  afterEach(resetClock);

  it('does not label a membership ending more than ten local days away as expiring', async () => {
    setClock(fixedClock(new Date('2026-12-02T03:00:00Z')));
    const repo = {
      riskMembersPage: vi.fn().mockResolvedValue({ items: [
        {
          memberId: '1',
          fullName: 'A',
          lastAttendanceAt: null,
          membershipEndsAt: '2026-12-13',
          sessionsRemaining: null,
        },
        {
          memberId: '2',
          fullName: 'B',
          lastAttendanceAt: null,
          membershipEndsAt: '2026-12-12',
          sessionsRemaining: null,
        },
      ], total: 2 }),
    };
    const service = new DashboardService(
      repo as unknown as DashboardRepository,
      {} as AuditService,
      {} as NotifierPort,
    );
    const result = await service.riskMembers();
    expect(result.items[0].reasons).not.toContain('Gói sắp hết hạn');
    expect(result.items[1].reasons).toContain('Gói sắp hết hạn');
    expect(result.total).toBe(2);
  });

  it('uses the selected local calendar day or month and rejects future dates', async () => {
    setClock(fixedClock(new Date('2026-12-02T03:00:00Z')));
    const repo = {
      summary: vi
        .fn()
        .mockResolvedValue({ overview: {}, ranks: [], risks: [], redemptions: [], attendanceSeries: [] }),
    };
    const service = new DashboardService(
      repo as unknown as DashboardRepository,
      {} as AuditService,
      {} as NotifierPort,
    );
    await service.summary('DAY', undefined, '2026-11-15');
    expect(repo.summary).toHaveBeenLastCalledWith(
      expect.objectContaining({
        from: new Date('2026-11-14T17:00:00.000Z'),
        to: new Date('2026-11-15T17:00:00.000Z'),
      }),
    );
    await service.summary('MONTH', undefined, '2026-11-15');
    expect(repo.summary).toHaveBeenLastCalledWith(
      expect.objectContaining({
        from: new Date('2026-10-31T17:00:00.000Z'),
        to: new Date('2026-11-30T17:00:00.000Z'),
      }),
    );
    await expect(service.summary('DAY', undefined, '2026-12-03')).rejects.toMatchObject({
      code: 'DASHBOARD_FUTURE_DATE',
    });
    await service.summary('DAY', undefined, '2026-11-15', undefined, undefined, '2026-10');
    expect(repo.summary).toHaveBeenLastCalledWith(expect.objectContaining({
      chartFrom: new Date('2026-09-30T17:00:00.000Z'),
      chartTo: new Date('2026-10-31T17:00:00.000Z'),
    }));
    await expect(service.summary('DAY', undefined, undefined, undefined, undefined, '2027-01')).rejects.toMatchObject({ code: 'DASHBOARD_FUTURE_DATE' });
  });

  it('passes risk pagination and all selected branches without changing the total', async () => {
    setClock(fixedClock(new Date('2026-12-02T03:00:00Z')));
    const repo = { riskMembersPage: vi.fn().mockResolvedValue({ items: [], total: 41 }) };
    const service = new DashboardService(repo as unknown as DashboardRepository, {} as AuditService, {} as NotifierPort);
    const result = await service.riskMembers('An', undefined, 20, 20, ['branch-a', 'branch-b']);
    expect(repo.riskMembersPage).toHaveBeenCalledWith(expect.objectContaining({ branchIds: ['branch-a', 'branch-b'] }), 'An', 20, 20);
    expect(result).toEqual({ items: [], total: 41 });
  });

  it('reports known streak cohort percentages separately from unknown snapshots', async () => {
    setClock(fixedClock(new Date('2026-12-02T03:00:00Z')));
    const repo = { summary: vi.fn().mockResolvedValue({
      overview: { withStreakTotal: 4, withStreakRenewed: 3, withoutStreakTotal: 2, withoutStreakRenewed: 0, unknownStreakTotal: 5 },
      ranks: [], risks: [], redemptions: [], attendanceSeries: [], monthlyAttendanceSeries: [], riskCount: 0,
      renewalClasses: [{ classId: 'class-a', className: 'Lớp lịch sử', total: 4, renewed: 3 }], renewalClassUnknown: 2,
    }) };
    const service = new DashboardService(repo as unknown as DashboardRepository, {} as AuditService, {} as NotifierPort);
    const result = await service.summary('MONTH');
    expect(result.retention.streakGroups).toEqual({
      withStreak: { total: 4, renewed: 3, rate: 75 },
      withoutStreak: { total: 2, renewed: 0, rate: 0 },
      unknown: 5,
    });
    expect(result.retention.byClass).toEqual([{ classId: 'class-a', className: 'Lớp lịch sử', total: 4, renewed: 3, rate: 75 }]);
    expect(result.retention.classUnknownPackages).toBe(2);
  });
});
