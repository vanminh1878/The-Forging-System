import { afterEach, beforeAll, beforeEach, describe, expect, it } from 'vitest';

import { fixedClock, resetClock, setClock } from '../../src/common/utils/clock';
import { sql } from '../../src/db/sql';
import { bearer, bootTestApp, createStaff, login, nextPhone, registerMember } from '../helpers/test-app';
import type { TestContext } from '../helpers/test-app';

const NOW = new Date('2026-12-02T03:00:00Z');

describe('admin dashboard', () => {
  let ctx: TestContext;
  let adminToken: string;
  let memberToken: string;
  let memberId: string;

  beforeAll(async () => {
    ctx = await bootTestApp();
  });

  beforeEach(async () => {
    setClock(fixedClock(NOW));
    const admin = await createStaff({ role: 'ADMIN', fullName: 'Dashboard Admin', phone: nextPhone() });
    adminToken = (await login(ctx.api, admin.phone)).token;
    const member = await registerMember(ctx.api, { fullName: 'Rủi ro Dashboard' });
    memberToken = member.token;
    memberId = member.userId;
  });

  afterEach(resetClock);

  it('returns aggregate dashboard data only to admins', async () => {
    expect((await ctx.api.get('/api/v1/admin/dashboard')).status).toBe(401);
    expect((await ctx.api.get('/api/v1/admin/dashboard').set(bearer(memberToken))).status).toBe(403);

    const res = await ctx.api
      .get('/api/v1/admin/dashboard')
      .query({ period: 'MONTH' })
      .set(bearer(adminToken));
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({
      period: 'MONTH',
      activity: { activeMembers: 1, averageSessionsPerMember: 0, attendanceSeries: expect.any(Array) },
      weeklyGoal: { membersAtGoal: 0, streakRetention: { weeks4: 0, weeks8: 0, weeks12: 0 } },
      marks: { issued: 0, redeemed: 0, circulating: 0, giftCostVnd: 0 },
      retention: { renewalRate: 0, comebackMembers: 0 },
      armory: { pendingRedemptions: 0, deliveredRedemptions: 0, totalStock: 0, outOfStockRewards: 0 },
    });
    expect(res.body.data.risks).toContainEqual(
      expect.objectContaining({ memberId, fullName: 'Rủi ro Dashboard' }),
    );
  });

  it('lists risk members for admins and searches by member name', async () => {
    expect((await ctx.api.get('/api/v1/admin/dashboard/risks').set(bearer(memberToken))).status).toBe(403);
    const res = await ctx.api
      .get('/api/v1/admin/dashboard/risks')
      .query({ q: 'Rủi ro' })
      .set(bearer(adminToken));
    expect(res.status).toBe(200);
    expect(res.body.data).toContainEqual(expect.objectContaining({ memberId, fullName: 'Rủi ro Dashboard' }));
  });

  it('reports gift cost from the price at redemption time, for delivered orders only', async () => {
    resetClock(); // the delivery date is stamped by the database clock
    await ctx.tx(() =>
      ctx.services.points.award({ memberId, source: 'OPENING', marks: 300, note: 'Ví thử' }),
    );
    const branchId = await ctx.tx(() => sql.scalar<string>(`SELECT id FROM branches WHERE code='Q1'`));
    const reward = await ctx.api
      .post('/api/v1/admin/armory/rewards')
      .set(bearer(adminToken))
      .send({ sku: 'DASH-COST', name: 'Quà tính giá vốn', marksCost: 100, costVnd: 75000, stock: 3 });
    expect(reward.status).toBe(201);
    const rewardId = reward.body.data.id as string;
    const redeem = async () => {
      const res = await ctx.api
        .post('/api/v1/armory/redemptions')
        .set(bearer(memberToken))
        .send({ rewardId, pickupBranchId: branchId });
      expect(res.status).toBe(201);
      return res.body.data.redemption.id as string;
    };
    const delivered = await redeem();
    await redeem(); // stays pending: not a cost yet

    await ctx.api
      .patch(`/api/v1/admin/armory/rewards/${rewardId}`)
      .set(bearer(adminToken))
      .send({ costVnd: 90000, reason: 'Giá nhập mới' })
      .expect(200);
    for (const step of ['approve', 'deliver']) {
      await ctx.api
        .post(`/api/v1/staff/armory/redemptions/${delivered}/${step}`)
        .set(bearer(adminToken))
        .send({})
        .expect(200);
    }

    const res = await ctx.api
      .get('/api/v1/admin/dashboard')
      .query({ period: 'MONTH' })
      .set(bearer(adminToken));
    expect(res.status).toBe(200);
    expect(res.body.data.marks.giftCostVnd).toBe(75000);
  });

  it('sends one auditable personal reminder per risk member per day', async () => {
    const path = `/api/v1/admin/dashboard/risks/${memberId}/remind`;
    expect((await ctx.api.post(path).set(bearer(memberToken))).status).toBe(403);
    expect((await ctx.api.post(path).set(bearer(adminToken))).status).toBe(200);
    expect((await ctx.api.post(path).set(bearer(adminToken))).status).toBe(409);
    expect(
      await ctx.tx(() =>
        sql.scalar<number>(
          `SELECT count(*)::int FROM notifications WHERE user_id=$1 AND event_type='DASHBOARD_RISK_REMINDER'`,
          [memberId],
        ),
      ),
    ).toBe(1);
    expect(
      await ctx.tx(() =>
        sql.scalar<number>(
          `SELECT count(*)::int FROM audit_logs WHERE entity_id=$1 AND action='DASHBOARD_RISK_REMINDER_SENT'`,
          [memberId],
        ),
      ),
    ).toBe(1);
  });
});
