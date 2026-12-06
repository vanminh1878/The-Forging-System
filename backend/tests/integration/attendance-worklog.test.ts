import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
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

// Mon 2026-11-02, session 18:00-19:00 local (UTC+7); the clock stands later that evening.
const START = '2026-11-02T11:00:00.000Z';
const EVENING = '2026-11-02T16:00:00.000Z';

interface Item {
  status: string;
  coachNote: string | null;
  session: { title: string; date: string };
}

describe('attendance: ATT-08 work log and coach note', () => {
  let ctx: TestContext;
  let coach: { token: string; userId: string };
  let coach2: string;
  let reception: string;
  let admin: string;
  let q1: string;
  let lessonPlanId: string;
  let member: { token: string; userId: string };
  let other: { token: string; userId: string };

  async function session(title: string, start = START, extra: { lesson?: boolean; status?: string } = {}) {
    return (
      await ownerQuery<{ id: string }>(
        `INSERT INTO sessions (tenant_id, branch_id, session_type_code, coach_id, title, starts_at, ends_at, lesson_plan_id, status)
         VALUES ($1, $2, 'GROUP', $3, $4, $5, $5::timestamptz + interval '1 hour', $6, $7) RETURNING id`,
        [
          ctx.tenantId,
          q1,
          coach.userId,
          title,
          start,
          extra.lesson ? lessonPlanId : null,
          extra.status ?? 'SCHEDULED',
        ],
      )
    )[0].id;
  }
  async function attend(sessionId: string, status: string, memberId = member.userId) {
    await ownerQuery(
      `INSERT INTO attendances (tenant_id, session_id, member_id, attendance_status, checkin_at)
       VALUES ($1, $2, $3, $4, CASE WHEN $4 IN ('UPCOMING', 'ABSENT') THEN NULL ELSE $5::timestamptz END)`,
      [ctx.tenantId, sessionId, memberId, status, START],
    );
  }
  async function entry(title: string, start: string, status: string, memberId = member.userId) {
    const id = await session(title, start);
    await attend(id, status, memberId);
    return id;
  }

  const workLog = (query = '', token = member.token) =>
    ctx.api.get(`/api/v1/me/work-log${query}`).set(bearer(token));
  const titles = (res: { body: { data: Item[] } }) => res.body.data.map((i) => i.session.title);
  const note = (sessionId: string, body: object, token = coach.token, memberId = member.userId) =>
    ctx.api
      .put(`/api/v1/coach/sessions/${sessionId}/attendances/${memberId}/note`)
      .set(bearer(token))
      .send(body);
  const audits = async () =>
    Number(
      (
        await ownerQuery<{ n: string }>(
          `SELECT count(*) AS n FROM audit_logs al JOIN attendances a ON a.id::text = al.entity_id::text
            WHERE al.action = 'ATTENDANCE_NOTE_UPDATED' AND a.member_id = $1`,
          [member.userId],
        )
      )[0].n,
    );

  beforeAll(async () => {
    ctx = await bootTestApp();
    const staff = async (role: 'COACH' | 'ADMIN' | 'RECEPTIONIST') => {
      const s = await createStaff({ role, fullName: `Nhân sự ${role}`, phone: nextPhone() });
      return { token: (await login(ctx.api, s.phone)).token, userId: s.userId };
    };
    coach = await staff('COACH');
    coach2 = (await staff('COACH')).token;
    reception = (await staff('RECEPTIONIST')).token;
    admin = (await staff('ADMIN')).token;
    q1 = (await ownerQuery<{ id: string }>(`SELECT id FROM branches WHERE code = 'Q1'`))[0].id;
    lessonPlanId = (
      await ownerQuery<{ id: string }>(`SELECT id FROM lesson_plans ORDER BY lesson_no LIMIT 1`)
    )[0].id;
  });
  beforeEach(async () => {
    setClock(fixedClock(new Date(EVENING)));
    member = await registerMember(ctx.api);
    other = await registerMember(ctx.api);
  });
  afterAll(() => resetClock());

  it('is for learners only', async () => {
    expect((await ctx.api.get('/api/v1/me/work-log')).status).toBe(401);
    for (const token of [coach.token, reception, admin]) expect((await workLog('', token)).status).toBe(403);
  });

  it('shows a confirmed session with its completion, points and coach note', async () => {
    const id = await session('Boxing tối', START, { lesson: true });
    await attend(id, 'AWAITING_COACH');
    await ctx.api
      .put(`/api/v1/coach/sessions/${id}/attendances/${member.userId}`)
      .set(bearer(coach.token))
      .send({
        present: true,
        completionPercent: 90,
        attitude: true,
        attitudeReason: 'Chủ động',
        note: 'Thủ tốt',
      })
      .expect(200);
    const res = await workLog();
    expect(res.status).toBe(200);
    expect(res.body.data).toEqual([
      {
        attendanceId: expect.any(String),
        session: {
          id,
          title: 'Boxing tối',
          sessionType: 'GROUP',
          isExam: false,
          date: '2026-11-02',
          startsAt: START,
          endsAt: '2026-11-02T12:00:00.000Z',
          branch: { id: q1, name: expect.any(String) },
          coach: { id: coach.userId, fullName: 'Nhân sự COACH' },
          lessonPlan: { id: lessonPlanId, title: expect.any(String) },
        },
        status: 'CONFIRMED_PASS',
        checkinAt: START,
        completionPercent: 90,
        dpAwarded: 60,
        marksAwarded: 10,
        attitudeGranted: true,
        attitudeReason: 'Chủ động',
        coachNote: 'Thủ tốt',
        confirmedAt: EVENING,
      },
    ]);
    expect(res.body.meta).toMatchObject({ total: 1, totals: { passed: 1, dp: 60, marks: 10, attitude: 1 } });
  });

  it('lists my own history, latest first, without untouched registrations', async () => {
    await entry('chờ coach', '2026-11-02T11:00:00.000Z', 'AWAITING_COACH');
    await entry('vắng', '2026-11-01T11:00:00.000Z', 'ABSENT');
    await entry('chưa đạt', '2026-10-30T11:00:00.000Z', 'CONFIRMED_FAIL');
    await entry('sắp tới', '2026-11-09T11:00:00.000Z', 'UPCOMING');
    await entry('của người khác', '2026-11-02T12:00:00.000Z', 'ABSENT', other.userId);
    const res = await workLog();
    expect(titles(res)).toEqual(['chờ coach', 'vắng', 'chưa đạt']);
    expect(res.body.data[0]).toMatchObject({ confirmedAt: null, completionPercent: null, coachNote: null });
    expect(res.body.data[0].session.lessonPlan).toBeNull();
    expect(titles(await workLog('', other.token))).toEqual(['của người khác']);
  });

  it('answers an empty history with zero totals', async () => {
    const res = await workLog();
    expect(res.body.data).toEqual([]);
    expect(res.body.meta).toMatchObject({ total: 0, totals: { passed: 0, dp: 0, marks: 0, attitude: 0 } });
  });

  it('filters by the local date of the session and by status, and pages', async () => {
    // 16:30Z is 23:30 local of the 1st; 17:30Z is 00:30 local of the 2nd.
    await entry('tối ngày 1', '2026-11-01T16:30:00.000Z', 'CONFIRMED_PASS');
    await entry('rạng sáng ngày 2', '2026-11-01T17:30:00.000Z', 'ABSENT');
    await entry('tối ngày 2', '2026-11-02T11:00:00.000Z', 'AWAITING_COACH');
    expect(titles(await workLog('?from=2026-11-02&to=2026-11-02'))).toEqual([
      'tối ngày 2',
      'rạng sáng ngày 2',
    ]);
    expect(titles(await workLog('?to=2026-11-01'))).toEqual(['tối ngày 1']);
    expect(titles(await workLog('?status=AWAITING_COACH'))).toEqual(['tối ngày 2']);
    const page = await workLog('?limit=2&page=2');
    expect(titles(page)).toEqual(['tối ngày 1']);
    expect(page.body.meta).toMatchObject({ page: 2, total: 3, totalPages: 2, totals: { passed: 1 } });
  });

  it.each(['?from=2026-13-01', '?from=2026-11-03&to=2026-11-02', '?status=UPCOMING', '?limit=101'])(
    'rejects %s',
    async (query) => {
      expect((await workLog(query)).status).toBe(400);
    },
  );

  it('lets only the coach of the session edit a note', async () => {
    const id = await entry('buổi', START, 'AWAITING_COACH');
    const url = `/api/v1/coach/sessions/${id}/attendances/${member.userId}/note`;
    expect((await ctx.api.put(url).send({ note: 'x' })).status).toBe(401);
    for (const token of [member.token, reception, admin]) {
      expect((await note(id, { note: 'x' }, token)).status).toBe(403);
    }
    expect((await note(id, { note: 'x' }, coach2)).status).toBe(404);
    const outsider = await note(id, { note: 'x' }, coach.token, other.userId);
    expect(outsider.body.error.code).toBe('MEMBER_NOT_IN_SESSION');
    expect(titles(await workLog())).toEqual(['buổi']);
    expect((await workLog()).body.data[0].coachNote).toBeNull();
  });

  it('edits the note of a passed session without touching the verdict or the points', async () => {
    const id = await entry('buổi', START, 'AWAITING_COACH');
    await ctx.api
      .put(`/api/v1/coach/sessions/${id}/attendances/${member.userId}`)
      .set(bearer(coach.token))
      .send({ present: true, completionPercent: 80 })
      .expect(200);
    const res = await note(id, { note: '  Tiến bộ rõ rệt 👊  ' });
    expect(res.status).toBe(200);
    expect(res.body.data).toEqual({
      attendanceId: expect.any(String),
      sessionId: id,
      memberId: member.userId,
      coachNote: 'Tiến bộ rõ rệt 👊',
    });
    expect((await workLog()).body.data[0]).toMatchObject({
      status: 'CONFIRMED_PASS',
      completionPercent: 80,
      dpAwarded: 55,
      coachNote: 'Tiến bộ rõ rệt 👊',
    });
    await note(id, { note: 'Tiến bộ rõ rệt 👊' });
    expect(await audits()).toBe(1);
    const cleared = await note(id, { note: '   ' });
    expect(cleared.body.data.coachNote).toBeNull();
    expect(await audits()).toBe(2);
  });

  it.each(['AWAITING_COACH', 'ABSENT', 'CONFIRMED_FAIL'])('also works on %s', async (status) => {
    const id = await entry('buổi', START, status);
    expect((await note(id, { note: 'a'.repeat(500) })).status).toBe(200);
  });

  it('needs a check-in or a review first', async () => {
    const untouched = await entry('đăng ký', START, 'UPCOMING');
    const res = await note(untouched, { note: 'x' });
    expect(res.status).toBe(422);
    expect(res.body.error.code).toBe('ATTENDANCE_NOT_REVIEWED');
  });

  it('refuses a cancelled or not yet started session', async () => {
    const cancelled = await session('huỷ', START, { status: 'CANCELLED' });
    await attend(cancelled, 'AWAITING_COACH');
    expect((await note(cancelled, { note: 'x' })).body.error.code).toBe('SESSION_CANCELLED');
    const future = await entry('mai', '2026-11-03T11:00:00.000Z', 'AWAITING_COACH');
    expect((await note(future, { note: 'x' })).body.error.code).toBe('SESSION_NOT_STARTED');
  });

  it.each([{}, { note: null }, { note: 7 }, { note: 'a'.repeat(501) }])(
    'rejects the body %o',
    async (body) => {
      const id = await entry('buổi', START, 'AWAITING_COACH');
      const res = await note(id, body);
      expect(res.status).toBe(400);
      expect(res.body.error.details[0].path).toBe('note');
    },
  );
});
