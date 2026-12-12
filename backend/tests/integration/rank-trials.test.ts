import { beforeAll, describe, expect, it } from 'vitest';
import {
  bearer,
  bootTestApp,
  createStaff,
  login,
  nextPhone,
  ownerQuery,
  registerMember,
} from '../helpers/test-app';
import type { StaffSeed, TestContext } from '../helpers/test-app';

/** RT-05..08: the examiner queue (paging, filters, visibility) and one request. */
describe('rank trial queue', () => {
  let ctx: TestContext;
  let coach: string;
  let headCoach: string;
  let admin: string;
  let memberToken: string;
  /** Open trial ids by approver role, longest waiting first. */
  const open: Record<'COACH' | 'HEAD_COACH' | 'ADMIN', string[]> = { COACH: [], HEAD_COACH: [], ADMIN: [] };
  let decided: string;

  const staffToken = async (role: StaffSeed['role']) => {
    const staff = await createStaff({ role, fullName: `Staff ${role}`, phone: nextPhone() });
    return (await login(ctx.api, staff.phone)).token;
  };

  const insertTrial = async (
    approverRole: 'COACH' | 'HEAD_COACH' | 'ADMIN',
    requestedAt: string,
    status = 'PENDING',
  ) => {
    const member = await registerMember(ctx.api, { fullName: `Học viên ${requestedAt}` });
    memberToken = member.token;
    const rows = await ownerQuery<{ id: string }>(
      `INSERT INTO rank_trial_requests
         (tenant_id, member_id, target_rank_id, approver_role, status, requested_at, eligibility_snapshot)
       SELECT r.tenant_id, $1, r.id, $2, $3, $4, '{"dp":15000,"monthsIn":12.5,"rank":"The Fighter"}'::jsonb
         FROM ranks r WHERE r.rank_order = $5 RETURNING id`,
      [member.userId, approverRole, status, requestedAt, approverRole === 'ADMIN' ? 7 : 6],
    );
    return rows[0].id;
  };

  const list = (token: string, query = '') => ctx.api.get(`/api/v1/rank-trials${query}`).set(bearer(token));
  const detail = (token: string, id: string) => ctx.api.get(`/api/v1/rank-trials/${id}`).set(bearer(token));
  const ids = (body: { data: { id: string }[] }) => body.data.map((t) => t.id);

  beforeAll(async () => {
    ctx = await bootTestApp();
    coach = await staffToken('COACH');
    headCoach = await staffToken('HEAD_COACH');
    admin = await staffToken('ADMIN');

    open.ADMIN.push(await insertTrial('ADMIN', '2026-01-01T00:00:00Z'));
    open.ADMIN.push(await insertTrial('ADMIN', '2026-01-02T00:00:00Z'));
    open.HEAD_COACH.push(await insertTrial('HEAD_COACH', '2026-02-01T00:00:00Z'));
    open.COACH.push(await insertTrial('COACH', '2026-03-01T00:00:00Z'));
    open.COACH.push(await insertTrial('COACH', '2026-03-02T00:00:00Z'));
    open.COACH.push(await insertTrial('COACH', '2026-03-03T00:00:00Z'));
    decided = await insertTrial('COACH', '2025-12-01T00:00:00Z', 'FAILED');
  });

  it('pages the open queue longest waiting first and reports the totals', async () => {
    const first = await list(admin, '?limit=4');
    expect(first.status).toBe(200);
    expect(first.body.meta).toEqual({ page: 1, limit: 4, total: 6, totalPages: 2 });
    expect(ids(first.body)).toEqual([...open.ADMIN, ...open.HEAD_COACH, open.COACH[0]]);
    expect(first.body.data[0]).toMatchObject({
      memberName: 'Học viên 2026-01-01T00:00:00Z',
      targetRankOrder: 7,
      approverRole: 'ADMIN',
      eligibilitySnapshot: { dp: 15000, monthsIn: 12.5, rank: 'The Fighter' },
    });

    const second = await list(admin, '?limit=4&page=2');
    expect(ids(second.body)).toEqual(open.COACH.slice(1));
  });

  it('defaults to page 1 of 20 and returns an empty page past the end', async () => {
    const res = await list(admin);
    expect(res.body.meta).toEqual({ page: 1, limit: 20, total: 6, totalPages: 1 });

    const beyond = await list(admin, '?page=9');
    expect(beyond.status).toBe(200);
    expect(beyond.body.data).toEqual([]);
    expect(beyond.body.meta.total).toBe(6);
  });

  it('includes decided requests only with status=ALL', async () => {
    expect(ids((await list(admin)).body)).not.toContain(decided);
    const all = await list(admin, '?status=ALL');
    expect(all.body.meta.total).toBe(7);
    expect(ids(all.body)).toContain(decided);
  });

  it('accepts the limit boundaries and rejects values outside them', async () => {
    expect((await list(admin, '?limit=1')).body.meta.totalPages).toBe(6);
    expect((await list(admin, '?limit=100')).status).toBe(200);
    for (const bad of [
      '?limit=0',
      '?limit=101',
      '?page=0',
      '?page=abc',
      '?status=DONE',
      '?approverRole=MEMBER',
    ]) {
      expect((await list(admin, bad)).status, bad).toBe(400);
    }
  });

  it('filters by approver role on the server, so pages and totals match the filter', async () => {
    const res = await list(admin, '?approverRole=ADMIN&limit=1&page=2');
    expect(res.body.meta).toEqual({ page: 2, limit: 1, total: 2, totalPages: 2 });
    expect(ids(res.body)).toEqual([open.ADMIN[1]]);
  });

  it('shows each role only the ranks it may see', async () => {
    expect(ids((await list(coach)).body)).toEqual(open.COACH);
    expect(ids((await list(headCoach)).body)).toEqual([...open.HEAD_COACH, ...open.COACH]);

    const asked = await list(coach, '?approverRole=ADMIN');
    expect(asked.body.data).toEqual([]);
    expect(asked.body.meta.total).toBe(0);
  });

  it('returns one request, including a decided one', async () => {
    const res = await detail(coach, open.COACH[0]);
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({ id: open.COACH[0], targetRankOrder: 6, status: 'PENDING' });
    expect((await detail(coach, decided)).body.data.status).toBe('FAILED');
    expect((await detail(admin, open.ADMIN[0])).body.data.targetRankOrder).toBe(7);
  });

  it('keeps an admin rank out of reach of coaches', async () => {
    for (const token of [coach, headCoach]) {
      expect((await detail(token, open.ADMIN[0])).status).toBe(403);
      const res = await ctx.api
        .post(`/api/v1/rank-trials/${open.ADMIN[0]}/decision`)
        .set(bearer(token))
        .send({ result: 'FAIL' });
      expect(res.status).toBe(403);
    }
  });

  it('answers 404 for an unknown request and 400 for a malformed id', async () => {
    expect((await detail(admin, '00000000-0000-4000-8000-000000000000')).status).toBe(404);
    expect((await detail(admin, 'not-a-uuid')).status).toBe(400);
  });

  it('rejects learners, the front desk and anonymous callers', async () => {
    const reception = await staffToken('RECEPTIONIST');
    for (const token of [memberToken, reception]) {
      expect((await list(token)).status).toBe(403);
      expect((await detail(token, open.COACH[0])).status).toBe(403);
    }
    expect((await ctx.api.get('/api/v1/rank-trials')).status).toBe(401);
    expect((await ctx.api.get(`/api/v1/rank-trials/${open.COACH[0]}`)).status).toBe(401);
  });

  it('drops a decided request from the open queue', async () => {
    const res = await ctx.api
      .post(`/api/v1/rank-trials/${open.ADMIN[1]}/decision`)
      .set(bearer(admin))
      .send({ result: 'FAIL', note: 'Chưa đạt kỹ thuật' });
    expect(res.body.data.status).toBe('FAILED');
    expect(ids((await list(admin, '?approverRole=ADMIN')).body)).toEqual([open.ADMIN[0]]);
    expect((await detail(admin, open.ADMIN[1])).body.data).toMatchObject({
      status: 'FAILED',
      resultNote: 'Chưa đạt kỹ thuật',
    });
  });
});
