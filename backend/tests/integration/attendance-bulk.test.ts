import { randomUUID } from 'node:crypto';
import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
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

// Mon 2026-11-02, session 18:00-19:00 local (UTC+7).
const START = '2026-11-02T11:00:00.000Z';

interface Item {
  memberId: string;
  outcome: 'REVIEWED' | 'SKIPPED';
  review?: { status: string; dpAwarded: number; attitudeGranted: boolean; sessionRefunded: boolean };
  error?: { code: string; message: string };
}

describe('attendance: ATT-05 bulk review', () => {
  let ctx: TestContext;
  let coach: { token: string; userId: string };
  let coach2: { token: string; userId: string };
  let adminId: string;
  let learnerToken: string;
  let reception: string;
  let q1: string;
  let packageTypeId: string;
  let sessionId: string;
  let members: string[];

  async function newMember() {
    const m = await registerMember(ctx.api);
    await ownerQuery(
      `INSERT INTO memberships (tenant_id, member_id, package_type_id, start_date, end_date, total_sessions, used_sessions, status)
       VALUES ($1, $2, $3, '2026-10-01', '2027-12-31', 36, 4, 'ACTIVE')`,
      [ctx.tenantId, m.userId, packageTypeId],
    );
    return m;
  }
  async function session(coachId = coach.userId, start = START) {
    return (
      await ownerQuery<{ id: string }>(
        `INSERT INTO sessions (tenant_id, branch_id, session_type_code, coach_id, title, starts_at, ends_at)
         VALUES ($1, $2, 'GROUP', $3, 'Boxing tối', $4, $4::timestamptz + interval '1 hour') RETURNING id`,
        [ctx.tenantId, q1, coachId, start],
      )
    )[0].id;
  }
  async function checkIn(sid: string, memberId: string) {
    await ownerQuery(
      `INSERT INTO attendances (tenant_id, session_id, member_id, membership_id, checkin_at, attendance_status)
       SELECT $1, $2, $3, id, $4, 'AWAITING_COACH' FROM memberships WHERE member_id = $3`,
      [ctx.tenantId, sid, memberId, START],
    );
    await ownerQuery(`UPDATE memberships SET used_sessions = used_sessions + 1 WHERE member_id = $1`, [
      memberId,
    ]);
  }
  /** On the roster without a check-in. */
  const register = (sid: string, memberId: string) =>
    ownerQuery(`INSERT INTO attendances (tenant_id, session_id, member_id) VALUES ($1, $2, $3)`, [
      ctx.tenantId,
      sid,
      memberId,
    ]);

  const bulk = (body: object, token = coach.token, sid = sessionId) =>
    ctx.api.post(`/api/v1/coach/sessions/${sid}/attendances/bulk`).set(bearer(token)).send(body);
  const passAll = (memberIds: string[], extra: object = {}, token = coach.token, sid = sessionId) =>
    bulk({ memberIds, present: true, completionPercent: 80, ...extra }, token, sid);
  const outcomes = (res: { body: { data: { results: Item[] } } }) =>
    res.body.data.results.map((r) => r.error?.code ?? r.review?.status);

  const ledgerCount = async (memberIds = members) =>
    Number(
      (
        await ownerQuery<{ n: string }>(
          `SELECT count(*) AS n FROM point_transactions WHERE member_id = ANY($1)`,
          [memberIds],
        )
      )[0].n,
    );
  const statuses = async (sid = sessionId) =>
    (
      await ownerQuery<{ attendance_status: string }>(
        `SELECT attendance_status FROM attendances WHERE session_id = $1 ORDER BY attendance_status`,
        [sid],
      )
    ).map((r) => r.attendance_status);
  const used = async (memberId: string) =>
    (
      await ownerQuery<{ used_sessions: number }>(
        `SELECT used_sessions FROM memberships WHERE member_id = $1`,
        [memberId],
      )
    )[0].used_sessions;

  beforeAll(async () => {
    ctx = await bootTestApp();
    const staff = async (role: 'COACH' | 'ADMIN' | 'RECEPTIONIST') => {
      const s = await createStaff({ role, fullName: role, phone: nextPhone() });
      return { token: (await login(ctx.api, s.phone)).token, userId: s.userId };
    };
    coach = await staff('COACH');
    coach2 = await staff('COACH');
    adminId = (await staff('ADMIN')).userId;
    reception = (await staff('RECEPTIONIST')).token;
    learnerToken = (await registerMember(ctx.api)).token;
    q1 = (await ownerQuery<{ id: string }>(`SELECT id FROM branches WHERE code = 'Q1'`))[0].id;
    packageTypeId = (
      await ownerQuery<{ id: string }>(`SELECT id FROM package_types WHERE code = 'BOOK_1'`)
    )[0].id;
  });
  beforeEach(async () => {
    setClock(fixedClock(new Date('2026-11-02T16:00:00.000Z')));
    await ownerQuery(`DELETE FROM system_configs`);
    await ownerQuery(`UPDATE attendances SET attitude_granted = false`);
    members = [(await newMember()).userId, (await newMember()).userId, (await newMember()).userId];
    sessionId = await session();
    for (const id of members) await checkIn(sessionId, id);
  });
  afterEach(() => vi.restoreAllMocks());
  afterAll(() => resetClock());

  it('401 anonymous, 403 learner and receptionist, 404 another coach', async () => {
    const url = `/api/v1/coach/sessions/${sessionId}/attendances/bulk`;
    expect((await ctx.api.post(url).send({ memberIds: members, present: false })).status).toBe(401);
    for (const token of [learnerToken, reception]) {
      expect((await passAll(members, {}, token)).status).toBe(403);
    }
    expect((await passAll(members, {}, coach2.token)).status).toBe(404);
    expect(await statuses()).toEqual(['AWAITING_COACH', 'AWAITING_COACH', 'AWAITING_COACH']);
  });

  it('refuses the whole request before the session starts', async () => {
    setClock(fixedClock(new Date('2026-11-02T10:00:00.000Z')));
    const res = await passAll(members);
    expect(res.status).toBe(422);
    expect(res.body.error.code).toBe('SESSION_NOT_STARTED');
  });

  it('passes everyone and keeps the order of the request', async () => {
    const order = [members[2], members[0], members[1]];
    const res = await passAll(order, { note: 'Buổi tốt' });
    expect(res.status).toBe(200);
    expect(res.body.data.summary).toEqual({ total: 3, reviewed: 3, skipped: 0 });
    expect(res.body.data.results.map((r: Item) => r.memberId)).toEqual(order);
    expect(res.body.data.results.map((r: Item) => r.review?.dpAwarded)).toEqual([55, 55, 55]);
    expect(await ledgerCount()).toBe(3);
  });

  it('skips the learners who cannot be reviewed and reports why', async () => {
    const notCheckedIn = (await newMember()).userId;
    await register(sessionId, notCheckedIn);
    const outsider = (await newMember()).userId;
    await passAll([members[0]], { completionPercent: 100 });

    const res = await passAll([members[0], notCheckedIn, outsider, members[1]]);
    expect(res.status).toBe(200);
    expect(outcomes(res)).toEqual([
      'ATTENDANCE_ALREADY_PASSED',
      'ATTENDANCE_NOT_CHECKED_IN',
      'MEMBER_NOT_IN_SESSION',
      'CONFIRMED_PASS',
    ]);
    expect(res.body.data.summary).toEqual({ total: 4, reviewed: 1, skipped: 3 });
    expect(res.body.data.results[1].error.message).toContain('check-in');
    expect(await ledgerCount([...members, notCheckedIn, outsider])).toBe(2);
    // The outsider got no attendance row.
    const rows = await ownerQuery(`SELECT 1 FROM attendances WHERE session_id = $1 AND member_id = $2`, [
      sessionId,
      outsider,
    ]);
    expect(rows).toHaveLength(0);
  });

  it('undoes everything of a skipped learner, the package included', async () => {
    await bulk({ memberIds: members, present: false });
    await ownerQuery(`UPDATE memberships SET status = 'EXPIRED' WHERE member_id = $1`, [members[1]]);
    const res = await passAll(members);
    expect(outcomes(res)).toEqual(['CONFIRMED_PASS', 'MEMBERSHIP_NOT_USABLE', 'CONFIRMED_PASS']);
    expect(await statuses()).toEqual(['ABSENT', 'CONFIRMED_PASS', 'CONFIRMED_PASS']);
    expect(await used(members[1])).toBe(4);
    expect(await used(members[0])).toBe(5);
  });

  it('marks several learners absent and gives each session back', async () => {
    const res = await bulk({ memberIds: members, present: false });
    expect(res.body.data.results.map((r: Item) => r.review?.sessionRefunded)).toEqual([true, true, true]);
    for (const id of members) expect(await used(id)).toBe(4);
  });

  it('records a fail for everyone below the threshold', async () => {
    const res = await passAll(members, { completionPercent: 50 });
    expect(outcomes(res)).toEqual(['CONFIRMED_FAIL', 'CONFIRMED_FAIL', 'CONFIRMED_FAIL']);
    expect(await ledgerCount()).toBe(0);
  });

  it('grants attitude up to the coach limit and warns about the rest', async () => {
    await ctx.tx(() => ctx.services.settings.set('points.coach_attitude_limit_per_day', 2, adminId, 'test'));
    const res = await passAll(members, { attitude: true, attitudeReason: 'Kỷ luật tốt' });
    expect(res.body.data.results.map((r: Item) => r.review?.attitudeGranted).sort()).toEqual([
      false,
      true,
      true,
    ]);
    expect(await ledgerCount()).toBe(5);
  });

  it('posts nothing twice when the same batch is sent again or at the same time', async () => {
    const [a, b] = await Promise.all([passAll(members), passAll([...members].reverse())]);
    expect([a.status, b.status]).toEqual([200, 200]);
    const again = await passAll(members);
    expect(again.body.data.summary).toEqual({ total: 3, reviewed: 3, skipped: 0 });
    expect(await ledgerCount()).toBe(3);
  });

  it('two coaches batching the same learners on one day neither deadlock nor count twice', async () => {
    const other = await session(coach2.userId, '2026-11-02T13:00:00.000Z');
    for (const id of members) await register(other, id);
    await ownerQuery(
      `UPDATE attendances SET attendance_status = 'AWAITING_COACH', checkin_at = $2 WHERE session_id = $1`,
      [other, '2026-11-02T13:00:00.000Z'],
    );
    const [a, b] = await Promise.all([
      passAll(members),
      passAll([...members].reverse(), {}, coach2.token, other),
    ]);
    expect([a.status, b.status]).toEqual([200, 200]);
    expect(await ledgerCount()).toBe(3);
  });

  it('rolls the whole batch back on an unexpected error', async () => {
    const award = ctx.services.points.award.bind(ctx.services.points);
    let calls = 0;
    vi.spyOn(ctx.services.points, 'award').mockImplementation(async (input) => {
      if (++calls === 2) throw new Error('boom');
      return award(input);
    });
    const res = await passAll(members);
    expect(res.status).toBe(500);
    expect(await statuses()).toEqual(['AWAITING_COACH', 'AWAITING_COACH', 'AWAITING_COACH']);
    expect(await ledgerCount()).toBe(0);
  });

  it('accepts 100 learners and rejects 101', async () => {
    const hundred = Array.from({ length: 100 }, () => randomUUID());
    const res = await passAll(hundred);
    expect(res.status).toBe(200);
    expect(res.body.data.summary).toEqual({ total: 100, reviewed: 0, skipped: 100 });
    expect((await passAll([...hundred, randomUUID()])).status).toBe(400);
  });

  it.each([
    ['no list', { present: false }, 'memberIds'],
    ['an empty list', { present: false, memberIds: [] }, 'memberIds'],
    ['a text instead of a list', { present: false, memberIds: 'abc' }, 'memberIds'],
    ['an id that is not a uuid', { present: false, memberIds: ['abc'] }, 'memberIds.0'],
    [
      'a repeated id',
      {
        present: false,
        memberIds: ['6f1c0a52-8d0e-4c0b-9a55-0b6f3a2f6c11', '6f1c0a52-8d0e-4c0b-9a55-0b6f3a2f6c11'],
      },
      'memberIds',
    ],
    [
      'a missing percent',
      { present: true, memberIds: ['6f1c0a52-8d0e-4c0b-9a55-0b6f3a2f6c11'] },
      'completionPercent',
    ],
  ])('rejects %s', async (_name, body, field) => {
    const res = await bulk(body);
    expect(res.status).toBe(400);
    expect(res.body.error.details.map((d: { path: string }) => d.path)).toContain(field);
  });
});
