import { afterAll, beforeAll, describe, expect, it } from 'vitest';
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

interface Item {
  attendanceId: string;
  status: string;
  confirmedAt: string;
  member: { id: string; fullName: string };
  session: { id: string; title: string };
}

describe('attendance: ATT-07 coach confirmation history', () => {
  let ctx: TestContext;
  let coach: { token: string; userId: string };
  let coach2: { token: string; userId: string };
  let empty: string;
  let learner: string;
  let reception: string;
  let admin: string;
  let q1: string;
  let an: string;
  let binh: string;

  const history = (query = '', token = coach.token) =>
    ctx.api.get(`/api/v1/coach/attendance-history${query}`).set(bearer(token));
  const titles = (res: { body: { data: Item[] } }) => res.body.data.map((i) => i.session.title);

  /** One reviewed attendance, confirmed by `coachId` at `confirmedAt`. */
  async function reviewed(r: {
    title: string;
    confirmedAt: string;
    memberId?: string;
    coachId?: string;
    status?: string;
    percent?: number | null;
    dp?: number;
    marks?: number;
    attitude?: boolean;
  }) {
    const coachId = r.coachId ?? coach.userId;
    const session = (
      await ownerQuery<{ id: string }>(
        `INSERT INTO sessions (tenant_id, branch_id, session_type_code, coach_id, title, starts_at, ends_at)
         VALUES ($1, $2, 'GROUP', $3, $4, $5::timestamptz - interval '1 hour', $5) RETURNING id`,
        [ctx.tenantId, q1, coachId, r.title, r.confirmedAt],
      )
    )[0].id;
    await ownerQuery(
      `INSERT INTO attendances (tenant_id, session_id, member_id, attendance_status, completion_percent, dp_awarded,
                                marks_awarded, attitude_granted, attitude_reason, coach_note, confirmed_by, confirmed_at,
                                counts_daily_limit)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, 'Ghi chú', $10, $11, false)`,
      [
        ctx.tenantId,
        session,
        r.memberId ?? an,
        r.status ?? 'CONFIRMED_PASS',
        r.percent ?? null,
        r.dp ?? 0,
        r.marks ?? 0,
        r.attitude ?? false,
        r.attitude ? 'Chủ động' : null,
        coachId,
        r.confirmedAt,
      ],
    );
    return session;
  }

  beforeAll(async () => {
    ctx = await bootTestApp();
    const staff = async (role: 'COACH' | 'HEAD_COACH' | 'ADMIN' | 'RECEPTIONIST') => {
      const s = await createStaff({ role, fullName: role, phone: nextPhone() });
      return { token: (await login(ctx.api, s.phone)).token, userId: s.userId };
    };
    coach = await staff('COACH');
    coach2 = await staff('COACH');
    empty = (await staff('HEAD_COACH')).token;
    reception = (await staff('RECEPTIONIST')).token;
    admin = (await staff('ADMIN')).token;
    const a = await registerMember(ctx.api, { fullName: 'Nguyễn Văn An' });
    learner = a.token;
    an = a.userId;
    binh = (await registerMember(ctx.api, { fullName: 'Trần Thị Bình' })).userId;
    q1 = (await ownerQuery<{ id: string }>(`SELECT id FROM branches WHERE code = 'Q1'`))[0].id;

    // Local time is UTC+7: 16:59:59.999Z is 23:59 of the 1st, 17:00Z is 00:00 of the 2nd.
    await reviewed({
      title: 'cuối ngày 1',
      confirmedAt: '2026-11-01T16:59:59.999Z',
      percent: 90,
      dp: 55,
      marks: 5,
    });
    await reviewed({
      title: 'đầu ngày 2',
      confirmedAt: '2026-11-01T17:00:00.000Z',
      memberId: binh,
      percent: 100,
      dp: 60,
      marks: 10,
      attitude: true,
    });
    await reviewed({
      title: 'chưa đạt',
      confirmedAt: '2026-11-02T10:00:00.000Z',
      status: 'CONFIRMED_FAIL',
      percent: 40,
    });
    await reviewed({
      title: 'vắng',
      confirmedAt: '2026-11-02T16:59:59.999Z',
      memberId: binh,
      status: 'ABSENT',
    });
    await reviewed({
      title: 'ngày 3',
      confirmedAt: '2026-11-02T17:00:00.000Z',
      percent: 70,
      dp: 55,
      marks: 5,
    });
    await reviewed({
      title: 'của coach khác',
      confirmedAt: '2026-11-02T11:00:00.000Z',
      coachId: coach2.userId,
      dp: 55,
    });
  });
  afterAll(() => resetClock());

  it('401 anonymous, 403 learner, receptionist and admin', async () => {
    expect((await ctx.api.get('/api/v1/coach/attendance-history')).status).toBe(401);
    for (const token of [learner, reception, admin]) expect((await history('', token)).status).toBe(403);
  });

  it('lists only my reviews, newest first, with totals', async () => {
    const res = await history();
    expect(res.status).toBe(200);
    expect(titles(res)).toEqual(['ngày 3', 'vắng', 'chưa đạt', 'đầu ngày 2', 'cuối ngày 1']);
    expect(res.body.meta).toEqual({
      page: 1,
      limit: 20,
      total: 5,
      totalPages: 1,
      totals: { passed: 3, dp: 170, marks: 20, attitude: 1 },
    });
    expect(res.body.data[3]).toEqual({
      attendanceId: expect.any(String),
      session: {
        id: expect.any(String),
        title: 'đầu ngày 2',
        sessionType: 'GROUP',
        isExam: false,
        startsAt: '2026-11-01T16:00:00.000Z',
        branch: { id: q1, name: expect.any(String) },
      },
      member: { id: binh, memberCode: expect.any(String), fullName: 'Trần Thị Bình', avatarUrl: null },
      status: 'CONFIRMED_PASS',
      completionPercent: 100,
      dpAwarded: 60,
      marksAwarded: 10,
      attitudeGranted: true,
      attitudeReason: 'Chủ động',
      coachNote: 'Ghi chú',
      confirmedAt: '2026-11-01T17:00:00.000Z',
    });
  });

  it('shows another coach only their own review', async () => {
    expect(titles(await history('', coach2.token))).toEqual(['của coach khác']);
  });

  it('answers an empty page with zero totals', async () => {
    const res = await history('', empty);
    expect(res.body.data).toEqual([]);
    expect(res.body.meta).toMatchObject({
      total: 0,
      totalPages: 1,
      totals: { passed: 0, dp: 0, marks: 0, attitude: 0 },
    });
  });

  it.each([
    ['?from=2026-11-02&to=2026-11-02', ['vắng', 'chưa đạt', 'đầu ngày 2']],
    ['?to=2026-11-01', ['cuối ngày 1']],
    ['?from=2026-11-03', ['ngày 3']],
    ['?from=2026-11-04', []],
    ['?status=ABSENT', ['vắng']],
    ['?status=CONFIRMED_FAIL&from=2026-11-02', ['chưa đạt']],
  ])('filters by local date and status: %s', async (query, expected) => {
    expect(titles(await history(query))).toEqual(expected);
  });

  it('pages through the list and keeps the totals of the whole filter', async () => {
    const res = await history('?limit=2&page=2&from=2026-11-02');
    expect(titles(res)).toEqual(['chưa đạt', 'đầu ngày 2']);
    expect(res.body.meta).toMatchObject({
      page: 2,
      limit: 2,
      total: 4,
      totalPages: 2,
      totals: { passed: 2, dp: 115 },
    });
    expect((await history('?limit=2&page=9')).body.data).toEqual([]);
  });

  it.each([
    '?from=2026-02-30',
    '?from=02-11-2026',
    '?to=hôm nay',
    '?from=2026-11-03&to=2026-11-02',
    '?status=UPCOMING',
    '?status=AWAITING_COACH',
    '?limit=0',
    '?limit=101',
    '?page=0',
  ])('rejects %s', async (query) => {
    const res = await history(encodeURI(query));
    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('VALIDATION_ERROR');
  });

  it('records a review made through the API', async () => {
    setClock(fixedClock(new Date('2026-11-05T11:30:00.000Z')));
    const session = await reviewed({
      title: 'qua API',
      confirmedAt: '2026-11-05T12:00:00.000Z',
      coachId: coach2.userId,
    });
    await ownerQuery(`UPDATE sessions SET coach_id = $2 WHERE id = $1`, [session, coach.userId]);
    await ownerQuery(
      `UPDATE attendances SET attendance_status = 'AWAITING_COACH', checkin_at = '2026-11-05T11:00:00Z',
                              confirmed_by = NULL, confirmed_at = NULL WHERE session_id = $1`,
      [session],
    );
    const token = (
      await login(
        ctx.api,
        (await ownerQuery<{ phone: string }>(`SELECT phone FROM users WHERE id = $1`, [coach.userId]))[0]
          .phone,
      )
    ).token;
    await ctx.api
      .put(`/api/v1/coach/sessions/${session}/attendances/${an}`)
      .set(bearer(token))
      .send({ present: true, completionPercent: 85 })
      .expect(200);
    const res = await history('?from=2026-11-05', token);
    expect(res.body.data).toEqual([
      expect.objectContaining({
        status: 'CONFIRMED_PASS',
        confirmedAt: '2026-11-05T11:30:00.000Z',
        dpAwarded: 55,
      }),
    ]);
  });
});
