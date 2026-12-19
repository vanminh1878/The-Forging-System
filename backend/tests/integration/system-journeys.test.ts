import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import { randomUUID } from 'node:crypto';
import { fixedClock, resetClock, setClock } from '../../src/common/utils/clock';
import { env } from '../../src/config/env';
import { sql } from '../../src/db/sql';
import { bearer, bootTestApp, createStaff, login, nextPhone, registerMember } from '../helpers/test-app';
import type { TestContext } from '../helpers/test-app';

// These end-to-end API journeys use the destructive integration harness and
// must only run against an isolated, disposable PostgreSQL database.
describe('core system journeys', () => {
  let ctx: TestContext;
  beforeEach(async () => { ctx = await bootTestApp(); });
  afterEach(resetClock);

  it('registers, activates a membership, trains, earns Marks and redeems a gift', async () => {
    setClock(fixedClock(new Date('2026-11-02T10:50:00Z')));
    const admin = await createStaff({ role: 'ADMIN', fullName: 'Journey Admin', phone: nextPhone() });
    const desk = await createStaff({ role: 'RECEPTIONIST', fullName: 'Journey Desk', phone: nextPhone() });
    const coach = await createStaff({ role: 'COACH', fullName: 'Journey Coach', phone: nextPhone() });
    const adminToken = (await login(ctx.api, admin.phone)).token;
    const deskToken = (await login(ctx.api, desk.phone)).token;
    const coachToken = (await login(ctx.api, coach.phone)).token;
    const learner = await registerMember(ctx.api, { fullName: 'Học viên HVP Journey' });
    const { branch, book } = await ctx.tx(async () => ({
      branch: (await sql.scalar<string>(`SELECT id FROM branches WHERE code='Q1'`))!,
      book: (await sql.scalar<string>(`SELECT id FROM package_types WHERE code='BOOK_1'`))!,
    }));
    await ctx.tx(() => sql.exec('UPDATE members SET home_branch_id=$2 WHERE user_id=$1', [learner.userId, branch]));
    const activated = await ctx.api.post(`/api/v1/members/${learner.userId}/memberships`)
      .set(bearer(deskToken)).send({ packageTypeId: book, branchId: branch, paymentEvidenceUrl: `${env.PUBLIC_BASE_URL}/files/evidence/abc.jpg` });
    expect(activated.status, JSON.stringify(activated.body)).toBe(201);
    expect(activated.body.data).toMatchObject({ mode: 'ACTIVATED', membership: { status: 'ACTIVE' } });
    const membershipId = activated.body.data.membership.id as string;
    const createdClass = await ctx.api.post('/api/v1/admin/classes').set(bearer(adminToken)).send({
      branchId: branch, name: 'Boxing Journey', sessionTypeCode: 'GROUP', defaultCoachId: coach.userId,
      weekdays: [1], startTime: '18:00', durationMinutes: 60, capacity: 10,
    });
    expect(createdClass.status, JSON.stringify(createdClass.body)).toBe(201);
    const classId = createdClass.body.data.id as string;
    const enrollment = await ctx.api.post(`/api/v1/admin/classes/${classId}/enrollments`)
      .set(bearer(deskToken)).send({ memberId: learner.userId, membershipId, startDate: '2026-11-02' });
    expect(enrollment.status, JSON.stringify(enrollment.body)).toBe(201);
    const sessionId = await ctx.tx(() => sql.scalar<string>(
      `SELECT id FROM sessions WHERE class_id=$1 AND starts_at='2026-11-02T11:00:00Z'`, [classId],
    ));
    expect(sessionId).toBeTruthy();
    const code = await ctx.api.get(`/api/v1/branches/${branch}/checkin-code`).set(bearer(deskToken));
    expect(code.status).toBe(200);
    const checkin = () => ctx.api.post('/api/v1/me/checkin').set(bearer(learner.token))
      .send({ payload: code.body.data.payload, sessionId });
    expect((await checkin()).status).toBe(201);
    expect((await checkin()).body.data.alreadyCheckedIn).toBe(true);
    setClock(fixedClock(new Date('2026-11-02T16:00:00Z')));
    const review = () => ctx.api.put(`/api/v1/coach/sessions/${sessionId}/attendances/${learner.userId}`)
      .set(bearer(coachToken)).send({ present: true, completionPercent: 80 });
    const confirmed = await review();
    expect(confirmed.status, JSON.stringify(confirmed.body)).toBe(200);
    expect((await review()).status).toBe(200);
    const training = await ctx.tx(async () => ({
      used: await sql.scalar<number>('SELECT used_sessions FROM memberships WHERE id=$1', [membershipId]),
      attendance: await sql.scalar<string>('SELECT attendance_status FROM attendances WHERE member_id=$1 AND session_id=$2', [learner.userId, sessionId]),
      transactions: await sql.scalar<number>(`SELECT count(*)::int FROM point_transactions WHERE member_id=$1 AND source='SESSION'`, [learner.userId]),
      marks: await sql.scalar<number>('SELECT marks_balance FROM members WHERE user_id=$1', [learner.userId]),
    }));
    expect(training).toMatchObject({ used: 1, attendance: 'CONFIRMED_PASS', transactions: 1 });
    expect(training.marks).toBeGreaterThan(0);
    const gift = await ctx.api.post('/api/v1/admin/armory/rewards').set(bearer(adminToken))
      .send({ sku: 'JOURNEY-GLOVE', name: 'Băng quấn tay Journey', marksCost: 1, costVnd: 75000, stock: 2 });
    expect(gift.status, JSON.stringify(gift.body)).toBe(201);
    const key = randomUUID();
    const redeem = () => ctx.api.post('/api/v1/armory/redemptions').set(bearer(learner.token))
      .send({ rewardId: gift.body.data.id, pickupBranchId: branch, idempotencyKey: key });
    const order = await redeem();
    expect(order.status, JSON.stringify(order.body)).toBe(201);
    expect((await redeem()).body.data.redemption.id).toBe(order.body.data.redemption.id);
    const orderId = order.body.data.redemption.id as string;
    const delivered = await ctx.api.post(`/api/v1/staff/armory/redemptions/${orderId}/decision`)
      .set(bearer(deskToken)).send({ status: 'DELIVERED' });
    expect(delivered.status, JSON.stringify(delivered.body)).toBe(200);
    const wallet = await ctx.tx(() => ctx.services.points.wallet(learner.userId));
    expect(wallet).toMatchObject({ marksBalance: training.marks! - 1, marksHeld: 0 });
    expect(await ctx.tx(() => sql.scalar<number>(`SELECT count(*)::int FROM point_transactions WHERE redemption_id=$1 AND source='ARMORY_REDEEM'`, [orderId]))).toBe(1);
    expect(await ctx.tx(() => sql.scalar<number>('SELECT stock FROM rewards WHERE id=$1', [gift.body.data.id]))).toBe(1);
    // Dashboard uses the DB delivery timestamp, whereas this journey's clock is fixed.
    // Verify current stock and attendance through its API, not a synthetic historical cost.
    const dashboard = await ctx.api.get('/api/v1/admin/dashboard').query({ period: 'MONTH', branchId: branch }).set(bearer(adminToken));
    expect(dashboard.status, JSON.stringify(dashboard.body)).toBe(200);
    expect(dashboard.body.data.activity).toMatchObject({ activeMembers: 1, attendedMembers: 1 });
    expect(dashboard.body.data.armory.totalStock).toBe(1);
  });

  it('links a renewal request to the active package and queues it once after staff approval', async () => {
    setClock(fixedClock(new Date('2026-10-24T05:00:00Z')));
    const desk = await createStaff({ role: 'RECEPTIONIST', fullName: 'Renewal Desk', phone: nextPhone() });
    const token = (await login(ctx.api, desk.phone)).token;
    const member = await registerMember(ctx.api, { fullName: 'Học viên gia hạn Journey' });
    const [book1, book2] = await ctx.tx(async () => Promise.all([
      sql.scalar<string>(`SELECT id FROM package_types WHERE code='BOOK_1'`),
      sql.scalar<string>(`SELECT id FROM package_types WHERE code='BOOK_2'`),
    ]));
    const evidence = `${env.PUBLIC_BASE_URL}/files/evidence/abc.jpg`;
    const activated = await ctx.api.post(`/api/v1/members/${member.userId}/memberships`).set(bearer(token))
      .send({ packageTypeId: book1, paymentEvidenceUrl: evidence });
    expect(activated.status, JSON.stringify(activated.body)).toBe(201);
    const oldId = activated.body.data.membership.id as string;
    const request = await ctx.api.post('/api/v1/me/renewal-requests').set(bearer(member.token)).send({ packageTypeId: book2 });
    expect(request.status, JSON.stringify(request.body)).toBe(201);
    expect(request.body.data.currentMembership.id).toBe(oldId);
    expect((await ctx.api.post('/api/v1/me/renewal-requests').set(bearer(member.token)).send({ packageTypeId: book2 })).status).toBe(409);
    const approve = await ctx.api.post(`/api/v1/renewal-requests/${request.body.data.id}/approve`)
      .set(bearer(token)).send({ paymentEvidenceUrl: evidence });
    expect(approve.status, JSON.stringify(approve.body)).toBe(200);
    const memberships = await ctx.tx(() => sql.many<{ status: string; previousMembershipId: string | null }>(
      'SELECT status,previous_membership_id FROM memberships WHERE member_id=$1 ORDER BY start_date', [member.userId],
    ));
    expect(memberships).toHaveLength(2);
    expect(memberships[1]).toMatchObject({ status: 'SCHEDULED', previousMembershipId: oldId });
    expect((await ctx.api.post(`/api/v1/renewal-requests/${request.body.data.id}/approve`)
      .set(bearer(token)).send({ paymentEvidenceUrl: evidence })).status).toBe(409);
  });
});
