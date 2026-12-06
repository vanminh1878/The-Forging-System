import { afterAll, beforeAll, describe, expect, it } from 'vitest';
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
import { fixedClock, resetClock, setClock } from '../../src/common/utils/clock';

const YEAR = 2061; // the closed season; the clock is pinned in the year after it
const MISSING = '00000000-0000-4000-8000-000000000000';

describe('leaderboard winners and prizes (LB-07)', () => {
  let ctx: TestContext;
  let admin: string;
  let adminId: string;
  const tokens: Record<'coach' | 'reception', string> = {} as never;
  const m: Record<'first' | 'second' | 'outsider', { token: string; userId: string; phone: string }> =
    {} as never;
  const ids: Record<'first' | 'second' | 'cancelled', string> = {} as never;

  const adminWinners = (year: number = YEAR, token = admin) =>
    ctx.api.get(`/api/v1/admin/leaderboard/seasons/${year}/winners`).set(bearer(token));
  const award = (id: string, body: unknown, token = admin) =>
    ctx.api
      .post(`/api/v1/admin/leaderboard/winners/${id}/award`)
      .set(bearer(token))
      .send(body as object);
  const results = (token: string, year: number = YEAR) =>
    ctx.api.get(`/api/v1/leaderboard/seasons/${year}/winners`).set(bearer(token));
  const audits = () =>
    ownerQuery<{ actor_id: string; entity_id: string; reason: string }>(
      `SELECT actor_id, entity_id, reason FROM audit_logs WHERE action = 'LEADERBOARD_PRIZE_AWARDED' ORDER BY id`,
    );

  beforeAll(async () => {
    ctx = await bootTestApp();
    const a = await createStaff({ role: 'ADMIN', fullName: 'Quản Trị BXH', phone: nextPhone() });
    adminId = a.userId;
    admin = (await login(ctx.api, a.phone)).token;
    const c = await createStaff({ role: 'COACH', fullName: 'LB Coach', phone: nextPhone() });
    tokens.coach = (await login(ctx.api, c.phone)).token;
    const r = await createStaff({ role: 'RECEPTIONIST', fullName: 'LB Reception', phone: nextPhone() });
    tokens.reception = (await login(ctx.api, r.phone)).token;
    m.first = await registerMember(ctx.api, { fullName: 'Đặng Văn Ơn' });
    m.second = await registerMember(ctx.api, { fullName: 'Bùi Thị Ân' });
    m.outsider = await registerMember(ctx.api, { fullName: 'Người Ngoài' });
    const third = await registerMember(ctx.api, { fullName: 'Bị Hủy' });

    const season = async (year: number, status: string) =>
      (
        await ownerQuery<{ id: string }>(
          `INSERT INTO leaderboard_seasons (tenant_id, season_year, starts_at, ends_at, status, closed_at, prize_top1)
           VALUES ($1, $2::int, make_timestamptz($2::int, 1, 1, 0, 0, 0, 'Asia/Ho_Chi_Minh'),
                   make_timestamptz($2::int + 1, 1, 1, 0, 0, 0, 'Asia/Ho_Chi_Minh'), $3,
                   CASE WHEN $3 = 'CLOSED' THEN now() END, 'Quà nhất') RETURNING id`,
          [ctx.tenantId, year, status],
        )
      )[0].id;
    const closed = await season(YEAR, 'CLOSED');
    await season(YEAR + 1, 'ACTIVE');
    await season(YEAR + 2, 'UPCOMING');
    const winner = async (
      member: string,
      position: number,
      dp: number,
      prize: string | null,
      status: string,
    ) =>
      (
        await ownerQuery<{ id: string }>(
          `INSERT INTO leaderboard_season_winners
             (tenant_id, season_id, member_id, rank_position, dp_total, prize, prize_status)
           VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING id`,
          [ctx.tenantId, closed, member, position, dp, prize, status],
        )
      )[0].id;
    ids.cancelled = await winner(third.userId, 3, 100, null, 'CANCELLED');
    ids.first = await winner(m.first.userId, 1, 900, 'Quà nhất', 'PENDING');
    ids.second = await winner(m.second.userId, 2, 800, null, 'PENDING');
    setClock(fixedClock(new Date(`${YEAR + 1}-02-10T03:00:00Z`)));
  });
  afterAll(async () => {
    resetClock();
    await ownerQuery(`DELETE FROM leaderboard_season_winners`);
    await ownerQuery(`DELETE FROM leaderboard_seasons WHERE season_year >= $1`, [YEAR]);
  });

  it('keeps the admin routes to admins', async () => {
    expect((await ctx.api.get(`/api/v1/admin/leaderboard/seasons/${YEAR}/winners`)).status).toBe(401);
    expect((await ctx.api.post(`/api/v1/admin/leaderboard/winners/${ids.first}/award`)).status).toBe(401);
    for (const token of [m.first.token, tokens.coach, tokens.reception]) {
      expect((await adminWinners(YEAR, token)).status).toBe(403);
      expect((await award(ids.first, { note: 'Đã trao' }, token)).status).toBe(403);
    }
    expect(await audits()).toHaveLength(0);
  });

  it('lists the winners in place order with contact details and prize state', async () => {
    const res = await adminWinners();
    expect(res.status).toBe(200);
    expect(res.body.data.season).toMatchObject({
      year: YEAR,
      status: 'CLOSED',
      winnersCount: 3,
      pendingCount: 2,
    });
    expect(res.body.data.items).toMatchObject([
      {
        id: ids.first,
        position: 1,
        fullName: 'Đặng Văn Ơn',
        phone: m.first.phone,
        dpTotal: 900,
        prize: 'Quà nhất',
        prizeStatus: 'PENDING',
        awardedAt: null,
        awardedByName: null,
        note: null,
      },
      { id: ids.second, position: 2, prize: null },
      { id: ids.cancelled, position: 3, prizeStatus: 'CANCELLED' },
    ]);
    expect((await adminWinners(YEAR + 1)).body.data.items).toEqual([]);
    const missing = await adminWinners(YEAR + 9);
    expect([missing.status, missing.body.error.code]).toEqual([404, 'LEADERBOARD_SEASON_NOT_FOUND']);
  });

  it('marks a prize as handed over once, with an audit row', async () => {
    const res = await award(ids.first, { note: '  Đã trao tại quầy Quận 1  ' });
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({
      id: ids.first,
      prizeStatus: 'AWARDED',
      awardedAt: `${YEAR + 1}-02-10T03:00:00.000Z`,
      awardedBy: adminId,
      awardedByName: 'Quản Trị BXH',
      note: 'Đã trao tại quầy Quận 1',
    });
    expect(await audits()).toEqual([
      { actor_id: adminId, entity_id: ids.first, reason: 'Đã trao tại quầy Quận 1' },
    ]);

    setClock(fixedClock(new Date(`${YEAR + 1}-03-01T03:00:00Z`)));
    const again = await award(ids.first, { note: 'Bấm lần nữa' });
    expect(again.status).toBe(200);
    expect(again.body.data).toEqual(res.body.data);
    expect(await audits()).toHaveLength(1);
    expect((await adminWinners()).body.data.season.pendingCount).toBe(1);
  });

  it('rejects a cancelled prize, an unknown winner and a bad note', async () => {
    const cancelled = await award(ids.cancelled, { note: 'Trao nhầm' });
    expect([cancelled.status, cancelled.body.error.code]).toEqual([409, 'LEADERBOARD_PRIZE_CANCELLED']);
    const unknown = await award(MISSING, { note: 'Không có ai' });
    expect([unknown.status, unknown.body.error.code]).toEqual([404, 'LEADERBOARD_WINNER_NOT_FOUND']);
    for (const body of [{}, { note: '' }, { note: 'ab' }, { note: '     ' }, { note: 'n'.repeat(501) }]) {
      expect((await award(ids.second, body)).status).toBe(400);
    }
    expect((await award('not-a-uuid', { note: 'Đã trao' })).status).toBe(400);
    expect((await award(ids.second, { note: 'n'.repeat(500) })).status).toBe(200);
  });

  it('shows members the winners without contact details, and only their own prize state', async () => {
    const res = await results(m.first.token);
    expect(res.status).toBe(200);
    expect(res.body.data.season).toMatchObject({ year: YEAR, status: 'CLOSED' });
    expect(res.body.data.season.prizes.top1).toBe('Quà nhất');
    expect(res.body.data.items[0]).toEqual({
      position: 1,
      memberId: m.first.userId,
      fullName: 'Đặng Văn Ơn',
      avatarUrl: null,
      dpTotal: 900,
      prize: 'Quà nhất',
      isMe: true,
    });
    expect(JSON.stringify(res.body.data.items)).not.toMatch(/phone|note|awarded|prizeStatus/);
    expect(res.body.data.me).toEqual({
      position: 1,
      dpTotal: 900,
      prize: 'Quà nhất',
      prizeStatus: 'AWARDED',
    });

    const outsider = await results(m.outsider.token);
    expect(outsider.body.data.me).toBeNull();
    expect((await results(tokens.coach)).body.data.me).toBeNull();
    expect((await results(m.first.token, YEAR + 1)).body.data.items).toEqual([]);
  });

  it('lists seasons to members without the one prepared ahead', async () => {
    const res = await ctx.api.get('/api/v1/leaderboard/seasons').set(bearer(m.outsider.token));
    expect(res.status).toBe(200);
    expect((res.body.data as { year: number }[]).map((s) => s.year)).toEqual([YEAR + 1, YEAR]);
    expect(res.body.data[0]).not.toHaveProperty('winnersCount');
    const hidden = await results(m.outsider.token, YEAR + 2);
    expect([hidden.status, hidden.body.error.code]).toEqual([404, 'LEADERBOARD_SEASON_NOT_FOUND']);
    expect((await results(m.outsider.token, 1999)).status).toBe(400);
  });

  it('requires a signed-in user for the member routes', async () => {
    expect((await ctx.api.get('/api/v1/leaderboard/seasons')).status).toBe(401);
    expect((await ctx.api.get(`/api/v1/leaderboard/seasons/${YEAR}/winners`)).status).toBe(401);
  });
});
