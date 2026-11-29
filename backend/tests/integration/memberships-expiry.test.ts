import { afterEach, beforeAll, describe, expect, it } from 'vitest';
import { DomainEvents, eventBus } from '../../src/common/events/event-bus';
import { fixedClock, resetClock, setClock } from '../../src/common/utils/clock';
import { db } from '../../src/db/database';
import { MembershipLifecycleRepository } from '../../src/modules/memberships/membership-lifecycle.repository';
import type { MembershipEvent } from '../../src/shared/events';
import {
  bearer,
  bootTestApp,
  createStaff,
  login,
  nextPhone,
  ownerQuery,
  registerMember,
} from '../helpers/test-app';
import type { TestContext } from '../helpers/test-app';

describe('expiry job (MJOB-01)', () => {
  let ctx: TestContext;
  let admin: string;
  let reception: string;
  let coach: string;
  let coachId: string;
  let classId: string;
  let branchId: string;
  let failFor: string | null = null;
  let sessionNo = 0;
  const expired: string[] = [];

  beforeAll(async () => {
    ctx = await bootTestApp();
    const mk = async (role: 'ADMIN' | 'RECEPTIONIST' | 'COACH') => {
      const s = await createStaff({ role, fullName: role, phone: nextPhone() });
      return { token: (await login(ctx.api, s.phone)).token, userId: s.userId };
    };
    admin = (await mk('ADMIN')).token;
    reception = (await mk('RECEPTIONIST')).token;
    const c = await mk('COACH');
    coach = c.token;
    coachId = c.userId;
    branchId = (await ownerQuery<{ id: string }>(`SELECT id FROM branches WHERE code = 'Q1'`))[0].id;
    classId = (
      await ownerQuery<{ id: string }>(
        `INSERT INTO classes (tenant_id, branch_id, name, session_type_code, weekdays, start_time, duration_minutes)
         VALUES ($1, $2, 'Lớp tối', 'GROUP', '{1}', '18:00', 60) RETURNING id`,
        [ctx.tenantId, branchId],
      )
    )[0].id;
    eventBus.on<MembershipEvent>(DomainEvents.MEMBERSHIP_EXPIRED, (e) => {
      if (e.memberId === failFor) throw new Error('listener hỏng');
      expired.push(e.memberId);
    });
  });
  afterEach(() => {
    failFor = null;
    resetClock();
  });

  /** 10:00 in Vietnam on the given day. */
  const on = (date: string) => setClock(fixedClock(new Date(`${date}T03:00:00Z`)));
  const run = async () => {
    const res = await ctx.api.post('/api/v1/admin/batch-jobs/expiry/run').set(bearer(admin));
    expect(res.status).toBe(200);
    expect(res.body.data.status).toBe('SUCCESS');
    return res.body.data.resultLines as string[];
  };

  const newMember = (fullName = 'Học Viên Hết Gói') => registerMember(ctx.api, { fullName });
  const give = async (
    memberId: string,
    p: { status?: string; start?: string; end?: string | null; total?: number | null; used?: number },
  ) =>
    (
      await ownerQuery<{ id: string }>(
        `INSERT INTO memberships (tenant_id, member_id, package_type_id, status, start_date, end_date, total_sessions, used_sessions)
         SELECT m.tenant_id, m.user_id, pt.id, $2, $3, $4, $5, $6 FROM members m, package_types pt
          WHERE m.user_id = $1 AND pt.code = 'BOOK_1' RETURNING id`,
        [
          memberId,
          p.status ?? 'ACTIVE',
          p.start ?? '2026-10-01',
          p.end === undefined ? '2026-12-31' : p.end,
          p.total === undefined ? 36 : p.total,
          p.used ?? 0,
        ],
      )
    )[0].id;
  /** A checked-in session of that package, still waiting for the coach. */
  const awaitCoach = async (memberId: string, membershipId: string) => {
    // One class cannot hold two sessions at the same instant.
    const startsAt = new Date(Date.UTC(2026, 10, 9, 0, sessionNo++));
    const endsAt = new Date(startsAt.getTime() + 3_600_000);
    const session = (
      await ownerQuery<{ id: string }>(
        `INSERT INTO sessions (tenant_id, class_id, branch_id, session_type_code, coach_id, title, starts_at, ends_at)
         VALUES ($1, $2, $3, 'GROUP', $4, 'Buổi cuối', $5, $6) RETURNING id`,
        [ctx.tenantId, classId, branchId, coachId, startsAt, endsAt],
      )
    )[0].id;
    return (
      await ownerQuery<{ id: string }>(
        `INSERT INTO attendances (tenant_id, session_id, member_id, membership_id, attendance_status, checkin_at)
         VALUES ($1, $2, $3, $4, 'AWAITING_COACH', '2026-11-09T11:00:00Z') RETURNING id`,
        [ctx.tenantId, session, memberId, membershipId],
      )
    )[0].id;
  };
  const grade = (attendanceId: string, status: string) =>
    ownerQuery(`UPDATE attendances SET attendance_status = $2 WHERE id = $1`, [attendanceId, status]);

  const member = async (id: string) =>
    (
      await ownerQuery<{ status: string; status_changed_via: string | null }>(
        `SELECT status, status_changed_via FROM members WHERE user_id = $1`,
        [id],
      )
    )[0];
  const pkg = async (id: string) =>
    (
      await ownerQuery<{ status: string; start_date: string; end_date: string | null }>(
        `SELECT status, to_char(start_date, 'YYYY-MM-DD') AS start_date, to_char(end_date, 'YYYY-MM-DD') AS end_date
           FROM memberships WHERE id = $1`,
        [id],
      )
    )[0];
  const notices = async (userId: string, event: string) =>
    ownerQuery<{ title: string; body: string }>(
      `SELECT title, body FROM notifications WHERE user_id = $1 AND event_type = $2`,
      [userId, event],
    );
  const deskNotices = async () =>
    ownerQuery<{ body: string }>(
      `SELECT body FROM staff_notifications WHERE to_role = 'RECEPTIONIST' AND event_type = 'MEMBERSHIP_EXPIRE'
        ORDER BY id`,
    );

  it('only lets admins run it', async () => {
    const url = '/api/v1/admin/batch-jobs/expiry/run';
    const m = await newMember();
    expect((await ctx.api.post(url)).status).toBe(401);
    for (const token of [m.token, coach, reception])
      expect((await ctx.api.post(url).set(bearer(token))).status).toBe(403);
  });

  it('keeps the last day, then expires the package and freezes the account once', async () => {
    const m = await newMember('Nguyễn Hết Hạn');
    const id = await give(m.userId, { end: '2026-11-10' });
    setClock(fixedClock(new Date('2026-11-10T16:59:00Z'))); // 23:59 in Vietnam on the last day
    await run();
    expect((await pkg(id)).status).toBe('ACTIVE');
    expect((await member(m.userId)).status).toBe('ACTIVE');

    const before = (await deskNotices()).length;
    setClock(fixedClock(new Date('2026-11-10T17:00:00Z'))); // 00:00 the next day
    const lines = await run();
    expect(lines.join('\n')).toContain('Nguyễn Hết Hạn');
    expect((await pkg(id)).status).toBe('EXPIRED');
    expect(await member(m.userId)).toEqual({ status: 'FROZEN', status_changed_via: 'BATCH' });
    expect(expired).toContain(m.userId);
    expect(await notices(m.userId, 'MEMBERSHIP_EXPIRE')).toEqual([
      expect.objectContaining({
        title: 'GÓI TẬP ĐÃ KẾT THÚC',
        body: expect.stringContaining('đã hết hạn'),
      }),
    ]);
    expect(await notices(m.userId, 'MEMBERSHIP_STATUS')).toHaveLength(0); // no second, generic notice
    const desk = await deskNotices();
    expect(desk).toHaveLength(before + 1);
    expect(desk.at(-1)!.body).toContain('Nguyễn Hết Hạn');
    const audits = await ownerQuery(
      `SELECT 1 FROM audit_logs WHERE action = 'MEMBERSHIP_EXPIRED' AND entity_id = $1 AND actor_id IS NULL`,
      [id],
    );
    expect(audits).toHaveLength(1);

    expect(await run()).toEqual(['Không có gói tập nào cần xử lý.']);
    expect(await notices(m.userId, 'MEMBERSHIP_EXPIRE')).toHaveLength(1);
    expect(await deskNotices()).toHaveLength(before + 1);
  });

  it('waits for the coach before closing a used-up package', async () => {
    on('2026-11-10');
    const m = await newMember();
    const id = await give(m.userId, { total: 36, used: 36 });
    const attendanceId = await awaitCoach(m.userId, id);
    await run();
    expect((await pkg(id)).status).toBe('ACTIVE');
    expect((await member(m.userId)).status).toBe('ACTIVE');

    await grade(attendanceId, 'CONFIRMED_PASS');
    await run();
    expect((await pkg(id)).status).toBe('COMPLETED');
    expect((await member(m.userId)).status).toBe('FROZEN');
    expect((await notices(m.userId, 'MEMBERSHIP_EXPIRE'))[0].body).toContain('đã dùng hết buổi');
  });

  it('holds the queued package back until the coach has graded, then starts it today', async () => {
    on('2026-11-10');
    const m = await newMember();
    const current = await give(m.userId, { total: 36, used: 36 });
    // Planned for after 31/12 with 30 days.
    const next = await give(m.userId, { status: 'SCHEDULED', start: '2027-01-01', end: '2027-01-30' });
    const attendanceId = await awaitCoach(m.userId, current);
    await run();
    expect([(await pkg(current)).status, (await pkg(next)).status]).toEqual(['ACTIVE', 'SCHEDULED']);

    const desk = (await deskNotices()).length;
    await grade(attendanceId, 'CONFIRMED_FAIL');
    await run();
    expect((await pkg(current)).status).toBe('COMPLETED');
    expect(await pkg(next)).toEqual({ status: 'ACTIVE', start_date: '2026-11-10', end_date: '2026-12-09' });
    expect((await member(m.userId)).status).toBe('ACTIVE');
    expect(await notices(m.userId, 'RENEWAL_COMPLETED')).toEqual([
      expect.objectContaining({ body: expect.stringContaining('09/12/2026') }),
    ]);
    expect(await deskNotices()).toHaveLength(desk);
  });

  it('also waits when the package was completed through the port', async () => {
    on('2026-11-10');
    const m = await newMember();
    const id = await give(m.userId, { total: 1, used: 0 });
    const attendanceId = await awaitCoach(m.userId, id);
    await ctx.tx(() => ctx.services.memberships.consumeSession(id));
    expect((await pkg(id)).status).toBe('COMPLETED');
    await run();
    expect((await member(m.userId)).status).toBe('ACTIVE');
    await grade(attendanceId, 'CONFIRMED_PASS');
    await run();
    expect((await member(m.userId)).status).toBe('FROZEN');
  });

  it('closes a package past its end date even with an ungraded session', async () => {
    on('2026-11-10');
    const m = await newMember();
    const id = await give(m.userId, { end: '2026-11-09', total: 36, used: 36 });
    await awaitCoach(m.userId, id);
    await run();
    expect((await pkg(id)).status).toBe('EXPIRED');
    expect((await member(m.userId)).status).toBe('FROZEN');
  });

  it('starts the queued package after an expiry and keeps the account active', async () => {
    on('2026-11-10');
    const m = await newMember();
    const old = await give(m.userId, { end: '2026-11-09' });
    const next = await give(m.userId, { status: 'SCHEDULED', start: '2026-11-10', end: '2026-12-09' });
    await run();
    expect((await pkg(old)).status).toBe('EXPIRED');
    expect(await pkg(next)).toEqual({ status: 'ACTIVE', start_date: '2026-11-10', end_date: '2026-12-09' });
    expect((await member(m.userId)).status).toBe('ACTIVE');
    expect(await notices(m.userId, 'MEMBERSHIP_EXPIRE')).toHaveLength(0);
  });

  it('leaves members without an ending package alone', async () => {
    on('2026-11-10');
    const never = await newMember();
    const unlimited = await newMember();
    const forever = await give(unlimited.userId, { end: null, total: null, used: 500 });
    await run();
    expect((await member(never.userId)).status).toBe('ACTIVE');
    expect((await member(unlimited.userId)).status).toBe('ACTIVE');
    expect((await pkg(forever)).status).toBe('ACTIVE');
  });

  it('does not undo a re-opening by staff, until a later package ends', async () => {
    on('2026-11-10');
    const m = await newMember();
    await give(m.userId, { end: '2026-11-09' });
    await run();
    on('2026-11-11');
    const res = await ctx.api
      .post(`/api/v1/members/${m.userId}/status`)
      .set(bearer(reception))
      .send({ status: 'ACTIVE', reason: 'Mở tạm cho học viên' });
    expect(res.status).toBeLessThan(300);
    on('2026-11-12');
    await run();
    expect((await member(m.userId)).status).toBe('ACTIVE');

    await give(m.userId, { start: '2026-11-12', end: '2026-11-12' });
    on('2026-11-13');
    await run();
    expect((await member(m.userId)).status).toBe('FROZEN');
  });

  it('never changes an INACTIVE account, and keeps a manual freeze when starting the queued package', async () => {
    on('2026-11-10');
    const gone = await newMember();
    const goneId = await give(gone.userId, { end: '2026-11-09' });
    const held = await newMember();
    await give(held.userId, { end: '2026-11-09' });
    const queued = await give(held.userId, { status: 'SCHEDULED', start: '2026-11-10', end: '2026-12-09' });
    await ownerQuery(`UPDATE members SET status = 'INACTIVE', status_since = now() WHERE user_id = $1`, [
      gone.userId,
    ]);
    await ownerQuery(
      `UPDATE members SET status = 'FROZEN', status_changed_via = 'MANUAL', status_since = now() WHERE user_id = $1`,
      [held.userId],
    );
    await run();
    expect((await pkg(goneId)).status).toBe('EXPIRED');
    expect((await member(gone.userId)).status).toBe('INACTIVE');
    expect((await pkg(queued)).status).toBe('ACTIVE');
    expect(await member(held.userId)).toEqual({ status: 'FROZEN', status_changed_via: 'MANUAL' });
  });

  it('rolls back only the member that failed', async () => {
    on('2026-11-10');
    const broken = await newMember('Bị Lỗi');
    const fine = await newMember('Vẫn Chạy');
    const brokenId = await give(broken.userId, { end: '2026-11-09' });
    const fineId = await give(fine.userId, { end: '2026-11-09' });
    failFor = broken.userId;
    const lines = await run();
    expect(lines.join('\n')).toContain('listener hỏng');
    expect((await pkg(brokenId)).status).toBe('ACTIVE');
    expect((await member(broken.userId)).status).toBe('ACTIVE');
    expect((await pkg(fineId)).status).toBe('EXPIRED');
    expect((await member(fine.userId)).status).toBe('FROZEN');
    failFor = null;
    await run();
    expect((await member(broken.userId)).status).toBe('FROZEN');
  });

  it('sees nothing of another tenant', async () => {
    const m = await newMember();
    await give(m.userId, { end: '2026-11-09' });
    const other = (
      await ownerQuery<{ id: string }>(
        `INSERT INTO tenants (code, name) VALUES ('mjob-other', 'Other gym')
         ON CONFLICT (code) DO UPDATE SET name = EXCLUDED.name RETURNING id`,
      )
    )[0].id;
    const repo = new MembershipLifecycleRepository();
    expect(await db.tenantTx(other, () => repo.expiryCandidates('2026-11-10'))).toEqual([]);
    expect(await ctx.tx(() => repo.expiryCandidates('2026-11-10'))).toContain(m.userId);
  });
});
