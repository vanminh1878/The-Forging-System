import { afterEach, beforeAll, describe, expect, it } from 'vitest';
import { fixedClock, resetClock, setClock } from '../../src/common/utils/clock';
import { env } from '../../src/config/env';
import {
  bearer,
  bootTestApp,
  createStaff,
  DEFAULT_PASSWORD,
  login,
  nextPhone,
  ownerQuery,
  registerMember,
} from '../helpers/test-app';
import type { TestContext } from '../helpers/test-app';

const EVIDENCE = `${env.PUBLIC_BASE_URL}/files/evidence/abc.jpg`;

describe('inactivity job (MJOB-03)', () => {
  let ctx: TestContext;
  let admin: string;
  let reception: string;
  let coach: string;
  let packageId: string;

  beforeAll(async () => {
    ctx = await bootTestApp();
    const mk = async (role: 'ADMIN' | 'RECEPTIONIST' | 'COACH') => {
      const s = await createStaff({ role, fullName: role, phone: nextPhone() });
      return (await login(ctx.api, s.phone)).token;
    };
    admin = await mk('ADMIN');
    reception = await mk('RECEPTIONIST');
    coach = await mk('COACH');
    packageId = (await ownerQuery<{ id: string }>(`SELECT id FROM package_types WHERE code = 'BOOK_1'`))[0]
      .id;
  });
  afterEach(() => resetClock());

  /** 10:00 in Vietnam on the given day. */
  const on = (date: string) => setClock(fixedClock(new Date(`${date}T03:00:00Z`)));
  const run = async () => {
    const res = await ctx.api.post('/api/v1/admin/batch-jobs/inactive/run').set(bearer(admin));
    expect(res.status).toBe(200);
    expect(res.body.data.status).toBe('SUCCESS');
    return res.body.data.resultLines as string[];
  };
  /** A learner who joined and was last seen on `lastSeen` (noon, Vietnam). */
  const quietMember = async (lastSeen: string, fullName = 'Học Viên Vắng') => {
    const m = await registerMember(ctx.api, { fullName });
    await ownerQuery(`UPDATE members SET joined_at = $2, last_activity_at = $2 WHERE user_id = $1`, [
      m.userId,
      `${lastSeen}T05:00:00Z`,
    ]);
    return m;
  };
  /** A package row; `closedAt` is when it was expired, completed or cancelled. */
  const give = (memberId: string, status: string, start: string, end: string | null, closedAt?: string) =>
    ownerQuery(
      `INSERT INTO memberships (tenant_id, member_id, package_type_id, status, start_date, end_date, expired_at, updated_at)
       VALUES ($1, $2, $3, $4, $5, $6, CASE WHEN $4 = 'EXPIRED' THEN $7::timestamptz END, COALESCE($7::timestamptz, now()))`,
      [ctx.tenantId, memberId, packageId, status, start, end, closedAt ?? null],
    );
  const statusOf = async (id: string) =>
    (await ownerQuery<{ status: string }>(`SELECT status FROM members WHERE user_id = $1`, [id]))[0].status;
  const notices = (userId: string, event: string) =>
    ownerQuery<{ body: string }>(`SELECT body FROM notifications WHERE user_id = $1 AND event_type = $2`, [
      userId,
      event,
    ]);
  const adminNotices = () =>
    ownerQuery<{ body: string }>(
      `SELECT body FROM staff_notifications WHERE to_role = 'ADMIN' AND event_type = 'ACCOUNT_INACTIVE' ORDER BY id`,
    );

  it('only lets admins run it', async () => {
    const url = '/api/v1/admin/batch-jobs/inactive/run';
    const m = await registerMember(ctx.api);
    expect((await ctx.api.post(url)).status).toBe(401);
    for (const token of [m.token, coach, reception])
      expect((await ctx.api.post(url).set(bearer(token))).status).toBe(403);
  });

  it('warns 30 days ahead once, then turns the account inactive on the deadline', async () => {
    const m = await quietMember('2025-11-20', 'Trần Vắng Lâu');
    on('2026-10-20'); // 31 days before 20/11/2026
    await run();
    expect(await notices(m.userId, 'INACTIVE_WARNING')).toHaveLength(0);

    on('2026-10-21'); // 30 days
    expect((await run()).join('\n')).toContain('Trần Vắng Lâu: cảnh báo, còn 30 ngày');
    on('2026-11-19');
    await run();
    const warnings = await notices(m.userId, 'INACTIVE_WARNING');
    expect(warnings).toEqual([{ body: expect.stringContaining('20/11/2026') }]);
    expect(await statusOf(m.userId)).toBe('ACTIVE');

    const before = (await adminNotices()).length;
    on('2026-11-20');
    expect((await run()).join('\n')).toContain('Trần Vắng Lâu: chuyển sang không hoạt động');
    expect(await statusOf(m.userId)).toBe('INACTIVE');
    expect(await notices(m.userId, 'ACCOUNT_INACTIVE')).toHaveLength(1);
    expect(await notices(m.userId, 'MEMBERSHIP_STATUS')).toHaveLength(0);
    const desk = await adminNotices();
    expect(desk).toHaveLength(before + 1);
    expect(desk.at(-1)!.body).toContain('Trần Vắng Lâu');
    const audit = await ownerQuery(
      `SELECT 1 FROM audit_logs WHERE action = 'MEMBERSHIP_STATUS_CHANGED' AND entity_id = $1 AND actor_id IS NULL`,
      [m.userId],
    );
    expect(audit).toHaveLength(1);
    const blocked = await ctx.api
      .post('/api/v1/auth/login')
      .send({ identifier: m.phone, password: DEFAULT_PASSWORD });
    expect([blocked.status, blocked.body.error.code]).toEqual([403, 'ACCOUNT_INACTIVE']);

    expect(await run()).toEqual(['Không có tài khoản nào cần xử lý.']);
    expect(await adminNotices()).toHaveLength(before + 1);
  });

  it('also turns a FROZEN account inactive and keeps its points', async () => {
    const m = await quietMember('2025-01-05');
    await ctx.tx(() =>
      ctx.services.points.award({ memberId: m.userId, source: 'OPENING', dp: 700, marks: 90, note: 'Đầu' }),
    );
    await ownerQuery(`UPDATE members SET status = 'FROZEN', status_since = '2025-03-01' WHERE user_id = $1`, [
      m.userId,
    ]);
    on('2026-11-20');
    await run();
    const row = (
      await ownerQuery<{ status: string; dp_balance: number; marks_balance: number }>(
        `SELECT status, dp_balance, marks_balance FROM members WHERE user_id = $1`,
        [m.userId],
      )
    )[0];
    expect(row).toEqual({ status: 'INACTIVE', dp_balance: 700, marks_balance: 90 });
  });

  it('counts from the end of the last package that ran', async () => {
    const m = await quietMember('2025-01-05');
    await give(m.userId, 'EXPIRED', '2025-01-01', '2025-12-31', '2025-12-31T20:00:00Z');
    // A queued package cancelled before it started does not count.
    await give(m.userId, 'CANCELLED', '2027-01-01', null, '2026-06-01T05:00:00Z');
    on('2026-11-01');
    await run();
    expect(await statusOf(m.userId)).toBe('ACTIVE');
    on('2026-12-31');
    await run();
    expect(await statusOf(m.userId)).toBe('INACTIVE');
  });

  it('counts from the day a used-up package was completed', async () => {
    const m = await quietMember('2025-01-05');
    await give(m.userId, 'COMPLETED', '2025-06-01', null);
    await ownerQuery(`UPDATE memberships SET updated_at = '2026-03-10T05:00:00Z' WHERE member_id = $1`, [
      m.userId,
    ]);
    on('2027-02-01');
    await run();
    expect(await statusOf(m.userId)).toBe('ACTIVE');
    on('2027-03-10');
    await run();
    expect(await statusOf(m.userId)).toBe('INACTIVE');
  });

  it('skips learners with a package, staff, merged accounts and recently active ones', async () => {
    const running = await quietMember('2024-01-01');
    await give(running.userId, 'ACTIVE', '2024-01-01', null);
    const queued = await quietMember('2024-01-01');
    await give(queued.userId, 'SCHEDULED', '2027-01-01', null);
    const staffToo = await quietMember('2024-01-01');
    await ownerQuery(`INSERT INTO user_roles (tenant_id, user_id, role_code) VALUES ($1, $2, 'COACH')`, [
      ctx.tenantId,
      staffToo.userId,
    ]);
    const kept = await quietMember('2026-11-01');
    const merged = await quietMember('2024-01-01');
    await ownerQuery(`UPDATE members SET duplicate_of_member_id = $2 WHERE user_id = $1`, [
      merged.userId,
      kept.userId,
    ]);
    on('2026-11-20');
    await run();
    for (const m of [running, queued, staffToo, kept, merged])
      expect(await statusOf(m.userId)).toBe('ACTIVE');
  });

  it('gives a re-opened account another 12 months', async () => {
    const m = await quietMember('2024-01-01');
    on('2026-11-20');
    await run();
    expect(await statusOf(m.userId)).toBe('INACTIVE');
    const reopen = await ctx.api
      .post(`/api/v1/members/${m.userId}/status`)
      .set(bearer(admin))
      .send({ status: 'ACTIVE', reason: 'Học viên quay lại' });
    expect(reopen.status).toBeLessThan(300);
    on('2026-11-21');
    await run();
    expect(await statusOf(m.userId)).toBe('ACTIVE');
    on('2027-11-20');
    await run();
    expect(await statusOf(m.userId)).toBe('INACTIVE');

    // Renewing at the desk brings it back too.
    on('2027-11-21');
    const renew = await ctx.api
      .post(`/api/v1/members/${m.userId}/memberships`)
      .set(bearer(reception))
      .send({ packageTypeId: packageId, paymentEvidenceUrl: EVIDENCE });
    expect(renew.body.data.reactivated).toBe(true);
    expect(await statusOf(m.userId)).toBe('ACTIVE');
  });
});
