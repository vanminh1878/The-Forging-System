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

const YEAR = 2041; // the clock is pinned inside it, so no other file's season can collide

describe('leaderboard season configuration (LB-04)', () => {
  let ctx: TestContext;
  let admin: string;
  let adminId: string;
  const others: Record<'member' | 'coach' | 'reception', string> = {} as never;

  const prizes = { top1: 'Găng tay Rival', top2: 'Túi đấm', top3: 'Áo HVP', top10: 'Băng quấn tay' };
  const url = (year: number | string = YEAR) => `/api/v1/admin/leaderboard/seasons/${year}`;
  const put = (year: number | string, body: unknown, token = admin) =>
    ctx.api
      .put(url(year))
      .set(bearer(token))
      .send(body as object);
  const audits = () =>
    ownerQuery<{ actor_id: string; reason: string; before_data: unknown; after_data: unknown }>(
      `SELECT actor_id, reason, before_data, after_data FROM audit_logs
        WHERE action = 'LEADERBOARD_SEASON_CONFIG' ORDER BY id`,
    );

  beforeAll(async () => {
    ctx = await bootTestApp();
    const a = await createStaff({ role: 'ADMIN', fullName: 'LB Admin', phone: nextPhone() });
    adminId = a.userId;
    admin = (await login(ctx.api, a.phone)).token;
    const c = await createStaff({ role: 'COACH', fullName: 'LB Coach', phone: nextPhone() });
    others.coach = (await login(ctx.api, c.phone)).token;
    const r = await createStaff({ role: 'RECEPTIONIST', fullName: 'LB Reception', phone: nextPhone() });
    others.reception = (await login(ctx.api, r.phone)).token;
    others.member = (await registerMember(ctx.api, { fullName: 'LB Member' })).token;
    setClock(fixedClock(new Date(`${YEAR}-06-15T05:00:00Z`)));
  });
  afterAll(async () => {
    resetClock();
    await ownerQuery(`DELETE FROM leaderboard_seasons WHERE season_year >= $1`, [YEAR - 5]);
  });

  it('is for admins only', async () => {
    expect((await ctx.api.get('/api/v1/admin/leaderboard/seasons')).status).toBe(401);
    expect((await ctx.api.put(url()).send({ prizes, reason: 'Công bố' })).status).toBe(401);
    for (const token of Object.values(others)) {
      expect((await ctx.api.get('/api/v1/admin/leaderboard/seasons').set(bearer(token))).status).toBe(403);
      expect((await put(YEAR, { prizes, reason: 'Công bố' }, token)).status).toBe(403);
    }
    expect(await audits()).toHaveLength(0);
  });

  it('creates the season of this year as ACTIVE on local calendar bounds and audits it', async () => {
    const res = await put(YEAR, { prizes, reason: 'Công bố giải thưởng' });
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({
      year: YEAR,
      status: 'ACTIVE',
      startsAt: `${YEAR - 1}-12-31T17:00:00.000Z`,
      endsAt: `${YEAR}-12-31T17:00:00.000Z`,
      closedAt: null,
      prizes,
      winnersCount: 0,
      pendingCount: 0,
    });
    const rows = await audits();
    expect(rows).toHaveLength(1);
    expect(rows[0]).toMatchObject({
      actor_id: adminId,
      reason: 'Công bố giải thưởng',
      before_data: null,
      after_data: { year: YEAR, prizes },
    });
  });

  it('creates next year as UPCOMING, with prizes that may stay unannounced', async () => {
    const empty = { top1: null, top2: null, top3: null, top10: null };
    const res = await put(YEAR + 1, { prizes: empty, reason: 'Mở sẵn mùa sau' });
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({ year: YEAR + 1, status: 'UPCOMING', prizes: empty });
    expect(await audits()).toHaveLength(2);
  });

  it('only creates seasons for this year and the next one', async () => {
    for (const year of [YEAR - 1, YEAR + 2]) {
      const res = await put(year, { prizes, reason: 'Sai năm' });
      expect([res.status, res.body.error.code]).toEqual([422, 'LEADERBOARD_SEASON_YEAR_INVALID']);
    }
    const rows = await ownerQuery(`SELECT 1 FROM leaderboard_seasons WHERE season_year IN ($1, $2)`, [
      YEAR - 1,
      YEAR + 2,
    ]);
    expect(rows).toHaveLength(0);
  });

  it('updates trimmed prizes with the old ones in the audit, and ignores an unchanged save', async () => {
    const next = { ...prizes, top1: '  Đai vô địch 🥇  ', top10: null };
    const res = await put(YEAR, { prizes: next, reason: '  Đổi quà hạng nhất  ' });
    expect(res.status).toBe(200);
    expect(res.body.data.prizes).toEqual({ ...next, top1: 'Đai vô địch 🥇' });
    const last = (await audits()).at(-1)!;
    expect(last.reason).toBe('Đổi quà hạng nhất');
    expect(last.before_data).toMatchObject({ prizes });

    const count = (await audits()).length;
    const again = await put(YEAR, { prizes: { ...next, top1: 'Đai vô địch 🥇' }, reason: 'Bấm lưu lần nữa' });
    expect(again.status).toBe(200);
    expect(await audits()).toHaveLength(count);
  });

  it('accepts the length limits and rejects what is outside them', async () => {
    const body = (top1: unknown, reason: unknown = 'Kiểm tra biên') => ({
      prizes: { ...prizes, top1 },
      reason,
    });
    for (const ok of [body('a'), body('ă'.repeat(200)), body('b', 'abc'), body('c', 'r'.repeat(500))]) {
      expect((await put(YEAR, ok)).status).toBe(200);
    }
    const bad = [
      body(''),
      body('    '),
      body('a'.repeat(201)),
      body(5),
      body(undefined),
      body('a', 'ab'),
      body('a', '   '),
      body('a', 'r'.repeat(501)),
      body('a', null),
      { prizes: { ...prizes, top4: 'x' }, reason: 'Thừa khóa' },
      { reason: 'Thiếu phần thưởng' },
    ];
    for (const wrong of bad) {
      const res = await put(YEAR, wrong);
      expect([res.status, res.body.error.code]).toEqual([400, 'VALIDATION_ERROR']);
    }
    for (const year of [1999, 2201, 'abc']) {
      expect((await put(year, { prizes, reason: 'Sai năm' })).status).toBe(400);
    }
  });

  it('refuses to change a closed season', async () => {
    await ownerQuery(
      `INSERT INTO leaderboard_seasons (tenant_id, season_year, starts_at, ends_at, status, closed_at)
       VALUES ($1, $2::int, '2038-01-01', '2039-01-01', 'CLOSED', '2039-01-01')`,
      [ctx.tenantId, YEAR - 3],
    );
    const res = await put(YEAR - 3, { prizes, reason: 'Sửa sau khi chốt' });
    expect([res.status, res.body.error.code]).toEqual([409, 'LEADERBOARD_SEASON_CLOSED']);
  });

  it('lists seasons newest first', async () => {
    const res = await ctx.api.get('/api/v1/admin/leaderboard/seasons').set(bearer(admin));
    expect(res.status).toBe(200);
    const years = (res.body.data as { year: number }[]).map((s) => s.year);
    expect(years).toEqual([YEAR + 1, YEAR, YEAR - 3]);
  });
});
