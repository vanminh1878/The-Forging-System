import { afterEach, beforeAll, describe, expect, it } from 'vitest';
import { fixedClock, resetClock, setClock } from '../../src/common/utils/clock';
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

describe('renewal reminder job (MJOB-04)', () => {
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
  afterEach(async () => {
    resetClock();
    // Packages of earlier cases must not be reminded about in later ones.
    await ownerQuery(`UPDATE memberships SET status = 'CANCELLED' WHERE tenant_id = $1`, [ctx.tenantId]);
  });

  /** 10:00 in Vietnam on the given day. */
  const on = (date: string) => setClock(fixedClock(new Date(`${date}T03:00:00Z`)));
  const run = async () => {
    const res = await ctx.api.post('/api/v1/admin/batch-jobs/reminder/run').set(bearer(admin));
    expect(res.status).toBe(200);
    expect(res.body.data.status).toBe('SUCCESS');
    return res.body.data.resultLines as string[];
  };
  const give = async (
    memberId: string,
    p: { status?: string; end?: string | null; total?: number | null; used?: number },
  ) =>
    (
      await ownerQuery<{ id: string }>(
        `INSERT INTO memberships (tenant_id, member_id, package_type_id, status, start_date, end_date, total_sessions, used_sessions)
         VALUES ($1, $2, $3, $4, '2026-10-01', $5, $6, $7) RETURNING id`,
        [
          ctx.tenantId,
          memberId,
          packageId,
          p.status ?? 'ACTIVE',
          p.end === undefined ? '2026-12-31' : p.end,
          p.total === undefined ? 36 : p.total,
          p.used ?? 0,
        ],
      )
    )[0].id;
  const reminders = (userId: string) =>
    ownerQuery<{ title: string; body: string; payload: { membershipId: string } }>(
      `SELECT title, body, payload FROM notifications WHERE user_id = $1 AND event_type = 'MEMBERSHIP_EXPIRE'`,
      [userId],
    );

  it('only lets admins run it', async () => {
    const url = '/api/v1/admin/batch-jobs/reminder/run';
    const m = await registerMember(ctx.api);
    expect((await ctx.api.post(url)).status).toBe(401);
    for (const token of [m.token, coach, reception])
      expect((await ctx.api.post(url).set(bearer(token))).status).toBe(403);
  });

  it('reminds at 7 days, not at 8, and only once per package', async () => {
    const m = await registerMember(ctx.api, { fullName: 'Lê Sắp Hết Hạn' });
    const id = await give(m.userId, { end: '2026-11-18' });
    on('2026-11-10'); // 8 days left
    await run();
    expect(await reminders(m.userId)).toHaveLength(0);

    on('2026-11-11'); // 7 days left
    expect((await run()).join('\n')).toContain('Lê Sắp Hết Hạn: đã nhắc gia hạn (còn 7 ngày, còn 36 buổi)');
    const [first] = await reminders(m.userId);
    expect(first.title).toBe('EARNED. NOT GIVEN.');
    expect(first.body).toContain('Gói tập của bạn sắp hết hạn');
    expect(first.body).not.toContain('{rank}');
    expect(first.payload).toEqual({ membershipId: id });

    on('2026-11-12');
    expect(await run()).toEqual(['Không có học viên nào cần nhắc.']);
    expect(await reminders(m.userId)).toHaveLength(1);

    // The next package gets its own reminder.
    await ownerQuery(`UPDATE memberships SET status = 'EXPIRED' WHERE id = $1`, [id]);
    await give(m.userId, { end: '2026-11-15' });
    await run();
    expect(await reminders(m.userId)).toHaveLength(2);
  });

  it('reminds on the last day, and by sessions left', async () => {
    on('2026-11-10');
    const lastDay = await registerMember(ctx.api);
    await give(lastDay.userId, { end: '2026-11-10' });
    const three = await registerMember(ctx.api);
    await give(three.userId, { total: 36, used: 33 });
    const two = await registerMember(ctx.api);
    await give(two.userId, { end: null, total: 36, used: 34 });
    await run();
    expect(await reminders(lastDay.userId)).toHaveLength(1);
    expect(await reminders(three.userId)).toHaveLength(0);
    expect(await reminders(two.userId)).toHaveLength(1);
  });

  it('skips ended, renewed, frozen and unlimited packages', async () => {
    on('2026-11-10');
    const mk = () => registerMember(ctx.api);
    const [past, usedUp, renewed, frozen, unlimited] = [
      await mk(),
      await mk(),
      await mk(),
      await mk(),
      await mk(),
    ];
    await give(past.userId, { end: '2026-11-09' });
    await give(usedUp.userId, { total: 36, used: 36 });
    await give(renewed.userId, { end: '2026-11-12' });
    await give(renewed.userId, { status: 'SCHEDULED' });
    await give(frozen.userId, { end: '2026-11-12' });
    await ownerQuery(`UPDATE members SET status = 'FROZEN', status_since = now() WHERE user_id = $1`, [
      frozen.userId,
    ]);
    await give(unlimited.userId, { end: null, total: null });
    await run();
    for (const m of [past, usedUp, renewed, frozen, unlimited])
      expect(await reminders(m.userId)).toHaveLength(0);
  });

  it('sends nothing when the template is turned off', async () => {
    on('2026-11-10');
    const m = await registerMember(ctx.api);
    await give(m.userId, { end: '2026-11-12' });
    const toggle = (enabled: boolean) =>
      ownerQuery(
        `UPDATE notification_templates SET is_enabled = $2 WHERE tenant_id = $1 AND event_type = 'MEMBERSHIP_EXPIRE'`,
        [ctx.tenantId, enabled],
      );
    await toggle(false);
    try {
      expect(await run()).toEqual(['Không có học viên nào cần nhắc.']);
      expect(await reminders(m.userId)).toHaveLength(0);
    } finally {
      await toggle(true);
    }
    await run();
    expect(await reminders(m.userId)).toHaveLength(1);
  });
});
