import { afterEach, beforeAll, beforeEach, describe, expect, it } from 'vitest';

import { fixedClock, resetClock, setClock } from '../../src/common/utils/clock';
import { sql } from '../../src/db/sql';
import { bearer, bootTestApp, createStaff, login, nextPhone, ownerQuery, registerMember } from '../helpers/test-app';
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
      marks: { issued: 0, redeemed: 0, circulating: 0, giftCostVnd: '0', giftCostUnknownCount: 0 },
      retention: { renewalRate: 0, comebackMembers: 0 },
      armory: { pendingRedemptions: 0, deliveredRedemptions: 0, totalStock: 0, outOfStockRewards: 0 },
    });
    expect(res.body.data.risks).toContainEqual(
      expect.objectContaining({ memberId, fullName: 'Rủi ro Dashboard' }),
    );
  });

  it('validates filters and returns a paginated risk total with a 12-month series', async () => {
    expect((await ctx.api.get('/api/v1/admin/dashboard').query({ branchIds: 'bad' }).set(bearer(adminToken))).status).toBe(400);
    expect((await ctx.api.get('/api/v1/admin/dashboard/risks').query({ page: 0 }).set(bearer(adminToken))).status).toBe(400);
    const summary = await ctx.api.get('/api/v1/admin/dashboard').query({ period: 'MONTH', date: '2026-11-01', branchIds: '' }).set(bearer(adminToken));
    expect(summary.status).toBe(200);
    expect(summary.body.data.activity.monthlyAttendanceSeries).toHaveLength(12);
    const risks = await ctx.api.get('/api/v1/admin/dashboard/risks').query({ page: 1, limit: 1, q: 'Rủi ro Dashboard' }).set(bearer(adminToken));
    expect(risks.status).toBe(200);
    expect(risks.body.meta).toMatchObject({ page: 1, limit: 1 });
    expect(risks.body.meta.total).toBeGreaterThanOrEqual(1);
    expect(risks.body.data).toHaveLength(1);
  });

  it('counts distinct students and the current filtered class cohort without treating empty days as sessions', async () => {
    const coach = await createStaff({ role: 'COACH', fullName: 'Coach Graph', phone: nextPhone() });
    const [branch] = await ownerQuery<{ id: string }>(`SELECT id FROM branches WHERE tenant_id=$1 AND code='Q1'`, [ctx.tenantId]);
    const [klass] = await ownerQuery<{ id: string }>(
      `INSERT INTO classes (tenant_id,branch_id,name,session_type_code,weekdays,start_time,duration_minutes)
       VALUES ($1,$2,'Graph class','GROUP','{3}','08:00',30) RETURNING id`, [ctx.tenantId, branch.id],
    );
    await ownerQuery(`INSERT INTO class_enrollments (tenant_id,class_id,member_id,start_date,status)
      VALUES ($1,$2,$3,'2026-01-01','ACTIVE')`, [ctx.tenantId, klass.id, memberId]);
    const sessions = await ownerQuery<{ id: string }>(
      `INSERT INTO sessions (tenant_id,class_id,branch_id,session_type_code,coach_id,starts_at,ends_at,status)
       VALUES ($1,$2,$3,'GROUP',$4,'2026-12-02T01:00:00Z','2026-12-02T01:30:00Z','COMPLETED'),
              ($1,$2,$3,'GROUP',$4,'2026-12-02T02:00:00Z','2026-12-02T02:30:00Z','COMPLETED') RETURNING id`,
      [ctx.tenantId, klass.id, branch.id, coach.userId],
    );
    await ownerQuery(`INSERT INTO attendances (tenant_id,session_id,member_id,attendance_status,counts_daily_limit)
      VALUES ($1,$2,$4,'CONFIRMED_PASS',false),($1,$3,$4,'CONFIRMED_PASS',false)`,
    [ctx.tenantId, sessions[0].id, sessions[1].id, memberId]);
    const result = await ctx.api.get('/api/v1/admin/dashboard')
      .query({ period: 'MONTH', chartMonth: '2026-12', classId: klass.id }).set(bearer(adminToken));
    expect(result.status, JSON.stringify(result.body)).toBe(200);
    expect(result.body.data.activity.attendanceSeries).toContainEqual(expect.objectContaining({
      day: '2026-12-02', attendanceCount: 2, uniqueMembers: 1, eligibleMembers: 1, eligibleAttended: 1, hasPastSessions: true,
    }));
    expect(result.body.data.activity.monthlyAttendanceSeries).toContainEqual(expect.objectContaining({
      day: '2026-12-01', uniqueMembers: 1, eligibleMembers: 1, eligibleAttended: 1, hasPastSessions: true,
    }));
    expect(result.body.data.activity.monthlyAttendanceSeries).toContainEqual(expect.objectContaining({
      day: '2026-11-01', hasPastSessions: false,
    }));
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

  it('reports the order-time gift cost for delivered orders only', async () => {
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
    expect(res.body.data.marks.giftCostVnd).toBe('75000');
  });

  it('attributes renewal to historical enrollments of the expired package, not current classes', async () => {
    const second = await registerMember(ctx.api, { fullName: 'Không rõ lớp' });
    const result = await ctx.tx(async () => {
      const branch = await sql.scalar<string>(`SELECT id FROM branches WHERE code='Q1'`);
      const packageId = await sql.scalar<string>(`SELECT id FROM package_types LIMIT 1`);
      const sessionType = await sql.scalar<string>(`SELECT code FROM session_types LIMIT 1`);
      const createClass = (name: string) => sql.scalar<string>(
        `INSERT INTO classes (tenant_id,branch_id,name,session_type_code,start_time,duration_minutes) VALUES ($1,$2,$3,$4,'18:00',60) RETURNING id`,
        [ctx.tenantId, branch, name, sessionType],
      );
      const a = await createClass('Lớp cũ A');
      const b = await createClass('Lớp cũ B');
      const old = await sql.scalar<string>(
        `INSERT INTO memberships (tenant_id,member_id,package_type_id,branch_id,start_date,end_date,status) VALUES ($1,$2,$3,$4,'2026-11-01','2026-11-20','EXPIRED') RETURNING id`,
        [ctx.tenantId, memberId, packageId, branch],
      );
      await sql.exec(`INSERT INTO memberships (tenant_id,member_id,package_type_id,branch_id,start_date,status,previous_membership_id) VALUES ($1,$2,$3,$4,'2026-11-15','SCHEDULED',$5)`, [ctx.tenantId, memberId, packageId, branch, old]);
      await sql.exec(`INSERT INTO class_enrollments (tenant_id,class_id,member_id,membership_id,start_date,end_date,status) VALUES ($1,$2,$3,$4,'2026-11-01','2026-11-20','ENDED'),($1,$5,$3,$4,'2026-11-01','2026-11-20','ENDED'),($1,$2,$3,$4,'2026-11-02','2026-11-19','ENDED')`, [ctx.tenantId,a,memberId,old,b]);
      await sql.exec(`INSERT INTO memberships (tenant_id,member_id,package_type_id,branch_id,start_date,end_date,status) VALUES ($1,$2,$3,$4,'2026-11-01','2026-11-20','EXPIRED')`, [ctx.tenantId,second.userId,packageId,branch]);
      return { a, b };
    });
    const response = await ctx.api.get('/api/v1/admin/dashboard').query({ period: 'MONTH', date: '2026-11-01' }).set(bearer(adminToken));
    expect(response.status).toBe(200);
    expect(response.body.data.retention.byClass).toEqual(expect.arrayContaining([
      expect.objectContaining({ classId: result.a, total: 1, renewed: 1, rate: 100 }),
      expect.objectContaining({ classId: result.b, total: 1, renewed: 1, rate: 100 }),
    ]));
    expect(response.body.data.retention.classUnknownPackages).toBeGreaterThanOrEqual(1);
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
