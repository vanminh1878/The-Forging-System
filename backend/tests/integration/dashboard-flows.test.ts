import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import { randomUUID } from 'node:crypto';
import { fixedClock, resetClock, setClock } from '../../src/common/utils/clock';
import { sql } from '../../src/db/sql';
import { bearer, bootTestApp, createStaff, login, nextPhone, registerMember } from '../helpers/test-app';
import type { TestContext } from '../helpers/test-app';

// Uses the shared integration harness, which resets the test database.
// Never execute this suite against a database containing valuable data.
const NOW = new Date('2026-12-02T03:00:00Z');

describe('admin dashboard end-to-end flows', () => {
  let ctx: TestContext;
  let adminId: string;
  let adminToken: string;
  let memberId: string;
  let memberToken: string;
  let branchA: string;
  let branchB: string;

  beforeEach(async () => {
    ctx = await bootTestApp();
    setClock(fixedClock(NOW));
    const admin = await createStaff({ role: 'ADMIN', fullName: 'Dashboard Admin', phone: nextPhone() });
    adminId = admin.userId;
    adminToken = (await login(ctx.api, admin.phone)).token;
    const member = await registerMember(ctx.api, { fullName: 'Dashboard Học viên A' });
    memberId = member.userId;
    memberToken = member.token;
    await ctx.tx(async () => {
      branchA = (await sql.scalar<string>(`SELECT id FROM branches WHERE code='Q1'`))!;
      branchB = (await sql.scalar<string>(`SELECT id FROM branches WHERE code='Q7'`))!;
      await sql.exec('UPDATE members SET home_branch_id=$2 WHERE user_id=$1', [memberId, branchA]);
    });
  });

  afterEach(resetClock);

  it('enforces role access and validates periods, dates, branches, class and pagination', async () => {
    const coach = await createStaff({ role: 'COACH', fullName: 'Coach Dashboard', phone: nextPhone() });
    const coachToken = (await login(ctx.api, coach.phone)).token;
    const summary = '/api/v1/admin/dashboard';
    const risks = '/api/v1/admin/dashboard/risks';
    const reminder = `${risks}/${memberId}/remind`;
    for (const path of [summary, risks]) {
      expect((await ctx.api.get(path)).status).toBe(401);
      expect((await ctx.api.get(path).set(bearer(memberToken))).status).toBe(403);
      expect((await ctx.api.get(path).set(bearer(coachToken))).status).toBe(403);
    }
    expect((await ctx.api.post(reminder)).status).toBe(401);
    expect((await ctx.api.post(reminder).set(bearer(coachToken))).status).toBe(403);
    for (const query of [
      { period: 'YEAR' }, { date: '2026-02-30' }, { date: '2026-12-03' },
      { chartMonth: '2027-01' }, { chartMonth: '2026-13' },
      { branchIds: `${branchA},invalid` }, { classId: 'invalid' },
    ]) {
      expect((await ctx.api.get(summary).query(query).set(bearer(adminToken))).status).toBe(400);
    }
    for (const query of [{ page: 0 }, { limit: 101 }, { branchId: 'invalid' }]) {
      expect((await ctx.api.get(risks).query(query).set(bearer(adminToken))).status).toBe(400);
    }
    expect((await ctx.api.post(`${risks}/invalid/remind`).set(bearer(adminToken))).status).toBe(400);
  });

  it('calculates attendance and weekly goal with branch, date and chart-only class filters', async () => {
    const other = await registerMember(ctx.api, { fullName: 'Dashboard Học viên B' });
    const fixture = await ctx.tx(async () => {
      await sql.exec('UPDATE members SET home_branch_id=$2 WHERE user_id=$1', [other.userId, branchB]);
      const classA = (await sql.scalar<string>(
        `INSERT INTO classes (tenant_id,branch_id,name,session_type_code,start_time,duration_minutes)
         VALUES ($1,$2,'Boxing A','GROUP','08:00',60) RETURNING id`, [ctx.tenantId, branchA],
      ))!;
      const classB = (await sql.scalar<string>(
        `INSERT INTO classes (tenant_id,branch_id,name,session_type_code,start_time,duration_minutes)
         VALUES ($1,$2,'Boxing B','GROUP','08:00',60) RETURNING id`, [ctx.tenantId, branchB],
      ))!;
      for (const [day, cls, branch, member] of [
        ['2026-11-30', classA, branchA, memberId],
        ['2026-12-01', classA, branchA, memberId],
        ['2026-12-02', classA, branchA, memberId],
        ['2026-12-01', classB, branchB, other.userId],
      ]) {
        const session = await sql.scalar<string>(
          `INSERT INTO sessions (tenant_id,class_id,branch_id,session_type_code,coach_id,starts_at,ends_at,status)
           VALUES ($1,$2,$3,'GROUP',$4,($5::date + time '08:00') AT TIME ZONE 'Asia/Ho_Chi_Minh',
                   ($5::date + time '09:00') AT TIME ZONE 'Asia/Ho_Chi_Minh','COMPLETED') RETURNING id`,
          [ctx.tenantId, cls, branch, adminId, day],
        );
        await sql.exec(
          `INSERT INTO attendances (tenant_id,session_id,member_id,attendance_status,checkin_at,completed_on)
           VALUES ($1,$2,$3,'CONFIRMED_PASS',($4::date + time '08:00') AT TIME ZONE 'Asia/Ho_Chi_Minh',$4)`,
          [ctx.tenantId, session, member, day],
        );
      }
      return { classB };
    });
    const get = (query: Record<string, string>) => ctx.api.get('/api/v1/admin/dashboard').query(query).set(bearer(adminToken));
    const a = await get({ period: 'MONTH', branchId: branchA });
    expect(a.status).toBe(200);
    expect(a.body.data.activity).toMatchObject({ activeMembers: 1, attendedMembers: 1, attendanceRate: 100, averageSessionsPerMember: 2 });
    expect(a.body.data.weeklyGoal).toMatchObject({ membersAtGoal: 1, hitRate: 100 });
    expect(a.body.data.activity.attendanceSeries).toEqual(expect.arrayContaining([
      expect.objectContaining({ day: '2026-12-01', attendanceCount: 1 }),
      expect.objectContaining({ day: '2026-12-02', attendanceCount: 1 }),
    ]));
    const filtered = await get({ period: 'MONTH', branchIds: `${branchA},${branchB}`, classId: fixture.classB });
    expect(filtered.status).toBe(200);
    expect(filtered.body.data.activity).toMatchObject({ activeMembers: 2, attendedMembers: 2, attendanceRate: 100 });
    expect(filtered.body.data.activity.attendanceSeries).toEqual(expect.arrayContaining([
      expect.objectContaining({ day: '2026-12-01', attendanceCount: 1 }),
      expect.objectContaining({ day: '2026-12-02', attendanceCount: 0 }),
    ]));
    const day = await get({ period: 'DAY', date: '2026-12-01', branchId: branchA });
    expect(day.status).toBe(200);
    expect(day.body.data.activity.averageSessionsPerMember).toBe(1);
    expect(day.body.data.from).toBe('2026-11-30T17:00:00.000Z');
    expect(day.body.data.to).toBe('2026-12-01T17:00:00.000Z');
    const week = await get({ period: 'WEEK', date: '2026-12-02', branchId: branchA });
    expect(week.status).toBe(200);
    expect(week.body.data.activity.averageSessionsPerMember).toBe(3);
  });

  it('uses true risk totals, stable pages, branch filtering, search and reasons', async () => {
    await ctx.tx(async () => {
      const packageId = await sql.scalar<string>('SELECT id FROM package_types LIMIT 1');
      await sql.exec(
        `INSERT INTO memberships (tenant_id,member_id,package_type_id,branch_id,start_date,end_date,total_sessions,used_sessions,status)
         VALUES ($1,$2,$3,$4,'2026-11-01','2026-12-12',10,8,'ACTIVE')`,
        [ctx.tenantId, memberId, packageId, branchA],
      );
      for (let i = 0; i < 25; i++) {
        const id = randomUUID();
        await sql.exec(
          `INSERT INTO users (id,tenant_id,email,password_hash,full_name,branch_id) VALUES ($1,$2,$3,'test','Dashboard Risk ' || $4::text,$5)`,
          [id, ctx.tenantId, `${id}@example.invalid`, i, i < 20 ? branchA : branchB],
        );
        await sql.exec('INSERT INTO members (user_id,tenant_id,member_code,home_branch_id) VALUES ($1,$2,$3,$4)',
          [id, ctx.tenantId, `DSH-${id}`, i < 20 ? branchA : branchB]);
      }
    });
    const get = (query: Record<string, string | number>) => ctx.api.get('/api/v1/admin/dashboard/risks').query(query).set(bearer(adminToken));
    const first = await get({ page: 1, limit: 20 });
    const second = await get({ page: 2, limit: 20 });
    expect(first.status).toBe(200);
    expect(second.status).toBe(200);
    expect(first.body.meta.total).toBe(26);
    expect(first.body.data).toHaveLength(20);
    expect(second.body.data).toHaveLength(6);
    const ids = [...first.body.data, ...second.body.data].map((r: { memberId: string }) => r.memberId);
    expect(new Set(ids).size).toBe(26);
    const branch = await get({ branchIds: branchA, page: 1, limit: 100 });
    expect(branch.body.meta.total).toBe(21);
    const searched = await get({ q: 'Dashboard Học viên A' });
    expect(searched.body.meta.total).toBe(1);
    expect(searched.body.data[0]).toMatchObject({ memberId, sessionsRemaining: 2,
      reasons: expect.arrayContaining(['Vắng tập từ 14 ngày', 'Gói sắp hết hạn', 'Còn 2 buổi']) });
    const summary = await ctx.api.get('/api/v1/admin/dashboard').set(bearer(adminToken));
    expect(summary.body.data.riskCount).toBe(26);
    expect(summary.body.data.risks).toHaveLength(20);
  });

  it('enforces reminder scope and records one notification and audit per local day', async () => {
    const path = `/api/v1/admin/dashboard/risks/${memberId}/remind`;
    expect((await ctx.api.post(path).query({ branchId: branchB }).set(bearer(adminToken))).status).toBe(404);
    expect((await ctx.api.post(path).query({ branchIds: branchA }).set(bearer(adminToken))).status).toBe(200);
    expect((await ctx.api.post(path).query({ branchIds: branchA }).set(bearer(adminToken))).status).toBe(409);
    const counts = await ctx.tx(async () => ({
      notifications: await sql.scalar<number>(`SELECT count(*)::int FROM notifications WHERE user_id=$1 AND event_type='DASHBOARD_RISK_REMINDER'`, [memberId]),
      audits: await sql.scalar<number>(`SELECT count(*)::int FROM audit_logs WHERE entity_id=$1 AND action='DASHBOARD_RISK_REMINDER_SENT'`, [memberId]),
    }));
    expect(counts).toEqual({ notifications: 1, audits: 1 });
    setClock(fixedClock(new Date('2026-12-03T03:00:00Z')));
    expect((await ctx.api.post(path).query({ branchId: branchA }).set(bearer(adminToken))).status).toBe(200);
  });

  it('reports ranks, Marks, snapshot costs, inventory and redemption history with the correct scope', async () => {
    await ctx.tx(async () => {
      await ctx.services.points.award({ memberId, source: 'OPENING', marks: 500, note: 'Dashboard integration' });
      const rank = await sql.scalar<string>('SELECT id FROM ranks WHERE rank_order=3');
      await sql.exec('UPDATE members SET current_rank_id=$2 WHERE user_id=$1', [memberId, rank]);
      const reward = await sql.scalar<string>(
        `INSERT INTO rewards (tenant_id,sku,name,marks_cost,stock,is_active)
         VALUES ($1,'DSH-GLOVES','Găng boxing',100,4,true) RETURNING id`, [ctx.tenantId],
      );
      await sql.exec(
        `INSERT INTO rewards (tenant_id,sku,name,marks_cost,stock,is_active)
         VALUES ($1,'DSH-WRAPS','Băng quấn tay',100,0,true)`, [ctx.tenantId],
      );
      for (const [code, status, snapshot] of [
        ['DSH-DELIVERED', 'DELIVERED', 75000],
        ['DSH-UNKNOWN', 'DELIVERED', null],
        ['DSH-PENDING', 'PENDING_PICKUP', 75000],
      ] as const) {
        await sql.exec(
          `INSERT INTO redemptions (tenant_id,redemption_code,member_id,reward_id,pickup_branch_id,marks_cost,status,idempotency_key,requested_at,decided_at,cost_vnd_snapshot)
           VALUES ($1,$2,$3,$4,$5,100,$6,$2,'2026-12-01T03:00:00Z',CASE WHEN $6='DELIVERED' THEN '2026-12-02T02:00:00Z'::timestamptz ELSE NULL END,$7)`,
          [ctx.tenantId, code, memberId, reward, branchA, status, snapshot],
        );
      }
    });
    const response = await ctx.api.get('/api/v1/admin/dashboard')
      .query({ period: 'MONTH', branchId: branchA }).set(bearer(adminToken));
    expect(response.status).toBe(200);
    expect(response.body.data.rankDistribution).toContainEqual(expect.objectContaining({ rankOrder: 3, memberCount: 1 }));
    expect(response.body.data.marks).toMatchObject({ issued: 500, redeemed: 0, circulating: 500, giftCostVnd: '75000', giftCostUnknownCount: 1 });
    expect(response.body.data.armory).toMatchObject({ pendingRedemptions: 1, deliveredRedemptions: 2, totalStock: 4, outOfStockRewards: 1 });
    expect(response.body.data.armory.history).toEqual(expect.arrayContaining([
      expect.objectContaining({ rewardName: 'Găng boxing', status: 'DELIVERED', count: 2 }),
      expect.objectContaining({ rewardName: 'Găng boxing', status: 'PENDING_PICKUP', count: 1 }),
    ]));
    const otherBranch = await ctx.api.get('/api/v1/admin/dashboard')
      .query({ period: 'MONTH', branchId: branchB }).set(bearer(adminToken));
    expect(otherBranch.status).toBe(200);
    expect(otherBranch.body.data.marks).toMatchObject({ issued: 0, circulating: 0, giftCostVnd: '0', giftCostUnknownCount: 0 });
    expect(otherBranch.body.data.armory).toMatchObject({ pendingRedemptions: 0, deliveredRedemptions: 0, totalStock: 4, outOfStockRewards: 1 });
  });

  it('reports renewal cohorts and unknown historical snapshots without guessing', async () => {
    const data = await ctx.tx(async () => {
      const packageId = await sql.scalar<string>('SELECT id FROM package_types LIMIT 1');
      const classId = await sql.scalar<string>(
        `INSERT INTO classes (tenant_id,branch_id,name,session_type_code,start_time,duration_minutes)
         VALUES ($1,$2,'Lớp lịch sử','GROUP','18:00',60) RETURNING id`, [ctx.tenantId, branchA],
      );
      const old = await sql.scalar<string>(
        `INSERT INTO memberships (tenant_id,member_id,package_type_id,branch_id,start_date,end_date,status,completed_at,streak_weeks_at_completion)
         VALUES ($1,$2,$3,$4,'2026-10-01','2026-11-20','COMPLETED','2026-11-20T03:00:00Z',4) RETURNING id`,
        [ctx.tenantId, memberId, packageId, branchA],
      );
      await sql.exec(
        `INSERT INTO memberships (tenant_id,member_id,package_type_id,branch_id,start_date,status,previous_membership_id)
         VALUES ($1,$2,$3,$4,'2026-11-21','SCHEDULED',$5)`, [ctx.tenantId, memberId, packageId, branchA, old],
      );
      await sql.exec(
        `INSERT INTO class_enrollments (tenant_id,class_id,member_id,membership_id,start_date,end_date,status)
         VALUES ($1,$2,$3,$4,'2026-10-01','2026-11-20','ENDED')`, [ctx.tenantId, classId, memberId, old],
      );
      await sql.exec(
        `INSERT INTO memberships (tenant_id,member_id,package_type_id,branch_id,start_date,end_date,status,completed_at,streak_weeks_at_completion)
         VALUES ($1,$2,$3,$4,'2026-10-01','2026-11-22','COMPLETED','2026-11-22T03:00:00Z',0),
                ($1,$2,$3,$4,'2026-10-01','2026-11-23','COMPLETED',NULL,NULL)`,
        [ctx.tenantId, memberId, packageId, branchA],
      );
      return { classId };
    });
    const response = await ctx.api.get('/api/v1/admin/dashboard')
      .query({ period: 'MONTH', date: '2026-11-01', branchId: branchA }).set(bearer(adminToken));
    expect(response.status).toBe(200);
    expect(response.body.data.retention).toMatchObject({
      renewalsCompleted: 1, renewalRequests: 2, renewalRate: 50, unknownCompletionCount: 1,
      classUnknownPackages: 1,
      streakGroups: { withStreak: { total: 1, renewed: 1, rate: 100 }, withoutStreak: { total: 1, renewed: 0, rate: 0 }, unknown: 0 },
    });
    expect(response.body.data.retention.byClass).toContainEqual(expect.objectContaining({ classId: data.classId, total: 1, renewed: 1, rate: 100 }));
  });
});
