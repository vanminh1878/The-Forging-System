import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { DomainEvents, eventBus } from '../../src/common/events/event-bus';
import { fixedClock, resetClock, setClock } from '../../src/common/utils/clock';
import type { AttendanceConfirmedEvent, CourseCompletedEvent } from '../../src/shared/events';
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

interface SessionSeed {
  start?: string;
  type?: 'GROUP' | 'ACADEMY' | 'WORKSHOP';
  isExam?: boolean;
  classId?: string;
}

describe('attendance: ATT-06 event, challenge and course progress', () => {
  let ctx: TestContext;
  let coach: { token: string; userId: string; phone: string };
  let adminId: string;
  let q1: string;
  let foundation: { id: string; total: number };
  let standard: string;
  let member: { token: string; userId: string };
  const confirmed: AttendanceConfirmedEvent[] = [];
  const finished: CourseCompletedEvent[] = [];

  const at = (iso: string) => setClock(fixedClock(new Date(iso)));

  async function newMember(packageCode = 'BOOK_1') {
    const m = await registerMember(ctx.api);
    await ownerQuery(
      `INSERT INTO memberships (tenant_id, member_id, package_type_id, start_date, end_date, total_sessions, used_sessions, status)
       SELECT $1, $2, id, '2026-10-01', '2027-12-31', NULL, 0, 'ACTIVE' FROM package_types WHERE code = $3`,
      [ctx.tenantId, m.userId, packageCode],
    );
    return m;
  }
  async function classOf(courseId: string | null) {
    return (
      await ownerQuery<{ id: string }>(
        `INSERT INTO classes (tenant_id, branch_id, name, session_type_code, course_id, weekdays, start_time, duration_minutes)
         VALUES ($1, $2, 'Lớp khoá', 'GROUP', $3, '{1}', '18:00', 60) RETURNING id`,
        [ctx.tenantId, q1, courseId],
      )
    )[0].id;
  }
  /** A session of the coach the member checked into. */
  async function ready(seed: SessionSeed = {}, memberId = member.userId) {
    const start = seed.start ?? START;
    const id = (
      await ownerQuery<{ id: string }>(
        `INSERT INTO sessions (tenant_id, class_id, branch_id, session_type_code, coach_id, title, starts_at, ends_at, is_exam)
         VALUES ($1, $2, $3, $4, $5, 'Boxing tối', $6, $6::timestamptz + interval '1 hour', $7) RETURNING id`,
        [
          ctx.tenantId,
          seed.classId ?? null,
          q1,
          seed.type ?? 'GROUP',
          coach.userId,
          start,
          seed.isExam ?? false,
        ],
      )
    )[0].id;
    await ownerQuery(
      `INSERT INTO attendances (tenant_id, session_id, member_id, membership_id, checkin_at, attendance_status)
       SELECT $1, $2, $3, id, $4, 'AWAITING_COACH' FROM memberships WHERE member_id = $3`,
      [ctx.tenantId, id, memberId, start],
    );
    return id;
  }
  const review = (sessionId: string, body: object, memberId = member.userId, token = coach.token) =>
    ctx.api.put(`/api/v1/coach/sessions/${sessionId}/attendances/${memberId}`).set(bearer(token)).send(body);
  const pass = async (sessionId: string, memberId = member.userId, token = coach.token) => {
    const res = await review(sessionId, { present: true, completionPercent: 80 }, memberId, token);
    expect(res.status).toBe(200);
    return res;
  };
  const eventsOf = (memberId = member.userId) => confirmed.filter((e) => e.memberId === memberId);

  async function challenge(
    context: 'SESSION' | 'WORKSHOP' | 'EXAM',
    target: number,
    memberId = member.userId,
  ) {
    const id = (
      await ownerQuery<{ id: string }>(
        `INSERT INTO challenges (tenant_id, title, challenge_type, context, target, starts_at, ends_at, status, completion_method)
         VALUES ($1, 'Thử thách tập', 'WEEKLY', $2, $3, '2026-11-01', '2026-12-01', 'OPEN', 'ATTENDANCE') RETURNING id`,
        [ctx.tenantId, context, target],
      )
    )[0].id;
    await ownerQuery(
      `INSERT INTO challenge_participations (tenant_id, challenge_id, member_id) VALUES ($1, $2, $3)`,
      [ctx.tenantId, id, memberId],
    );
    return id;
  }
  const participation = async (challengeId: string) =>
    (
      await ownerQuery<{ status: string; progress_value: number }>(
        `SELECT status, progress_value FROM challenge_participations WHERE challenge_id = $1`,
        [challengeId],
      )
    )[0];

  const enrollments = (memberId = member.userId) =>
    ownerQuery<{
      course_id: string;
      status: string;
      lessons_completed: number;
      confirmed_by: string | null;
      completed_at: Date | null;
    }>(
      `SELECT course_id, status, lessons_completed, confirmed_by, completed_at FROM course_enrollments
        WHERE member_id = $1 ORDER BY started_at, status`,
      [memberId],
    );
  const enrol = (status: string, lessons: number, memberId = member.userId) =>
    ownerQuery(
      `INSERT INTO course_enrollments (tenant_id, member_id, course_id, status, lessons_completed, started_at)
       VALUES ($1, $2, $3, $4, $5, '2026-10-01')`,
      [ctx.tenantId, memberId, foundation.id, status, lessons],
    );

  beforeAll(async () => {
    ctx = await bootTestApp();
    const c = await createStaff({ role: 'COACH', fullName: 'Coach', phone: nextPhone() });
    coach = { userId: c.userId, phone: c.phone, token: (await login(ctx.api, c.phone)).token };
    adminId = (await createStaff({ role: 'ADMIN', fullName: 'Admin', phone: nextPhone() })).userId;
    q1 = (await ownerQuery<{ id: string }>(`SELECT id FROM branches WHERE code = 'Q1'`))[0].id;
    const course = async (code: string) =>
      (
        await ownerQuery<{ id: string; total: number }>(
          `SELECT id, total_lessons AS total FROM courses WHERE code = $1`,
          [code],
        )
      )[0];
    foundation = await course('FOUNDATION');
    standard = (await course('THE_STANDARD')).id;
    eventBus.on<AttendanceConfirmedEvent>(DomainEvents.ATTENDANCE_CONFIRMED, (e) => {
      confirmed.push(e);
    });
    eventBus.on<CourseCompletedEvent>(DomainEvents.COURSE_COMPLETED, (e) => {
      finished.push(e);
    });
  });
  beforeEach(async () => {
    at(EVENING);
    // One challenge set per test.
    await ownerQuery(`UPDATE challenges SET status = 'CLOSED'`);
    member = await newMember();
  });
  afterEach(() => vi.restoreAllMocks());
  afterAll(() => resetClock());

  it('emits ATTENDANCE_CONFIRMED once, with the facts of the session', async () => {
    const id = await ready();
    await pass(id);
    await pass(id);
    const [row] = await ownerQuery<{ id: string; membership_id: string }>(
      `SELECT id, membership_id FROM attendances WHERE session_id = $1`,
      [id],
    );
    expect(eventsOf()).toEqual([
      {
        attendanceId: row.id,
        memberId: member.userId,
        sessionId: id,
        branchId: q1,
        sessionDate: '2026-11-02',
        completionPct: 80,
        isExam: false,
        sessionType: 'GROUP',
        confirmedBy: coach.userId,
        membershipId: row.membership_id,
      },
    ]);
  });

  it('stays silent for an absence, a fail and a second regular pass of the day', async () => {
    await review(await ready(), { present: false });
    await review(await ready({ start: '2026-11-02T12:00:00.000Z' }), {
      present: true,
      completionPercent: 50,
    });
    expect(eventsOf()).toEqual([]);
    expect(await enrollments()).toEqual([]);
    await pass(await ready({ start: '2026-11-02T13:00:00.000Z' }));
    await pass(await ready({ start: '2026-11-02T14:00:00.000Z' }));
    expect(eventsOf()).toHaveLength(1);
    expect((await enrollments())[0].lessons_completed).toBe(1);
  });

  it('is emitted for an event next to the regular session and for an exam', async () => {
    await pass(await ready());
    await pass(await ready({ type: 'WORKSHOP', start: '2026-11-02T13:00:00.000Z' }));
    const other = await newMember();
    await pass(await ready({ isExam: true, start: '2026-11-02T14:00:00.000Z' }, other.userId), other.userId);
    expect(eventsOf().map((e) => e.sessionType)).toEqual(['GROUP', 'WORKSHOP']);
    expect(eventsOf(other.userId)).toEqual([expect.objectContaining({ isExam: true })]);
  });

  it('advances a joined attendance challenge until the coach has to confirm it', async () => {
    const id = await challenge('SESSION', 2);
    await pass(await ready());
    expect(await participation(id)).toEqual({ status: 'JOINED', progress_value: 1 });
    // A second pass of the same day does not count.
    await pass(await ready({ start: '2026-11-02T13:00:00.000Z' }));
    expect(await participation(id)).toEqual({ status: 'JOINED', progress_value: 1 });
    at('2026-11-03T16:00:00.000Z');
    const phone = (await login(ctx.api, coach.phone)).token;
    await pass(await ready({ start: '2026-11-03T11:00:00.000Z' }), member.userId, phone);
    expect(await participation(id)).toEqual({ status: 'AWAITING_COACH', progress_value: 2 });
    const notices = await ownerQuery(
      `SELECT 1 FROM notifications WHERE user_id = $1 AND event_type = 'CHALLENGE_COMPLETED'`,
      [member.userId],
    );
    expect(notices).toHaveLength(1);
  });

  it.each([
    ['WORKSHOP', { type: 'WORKSHOP' as const }],
    ['EXAM', { isExam: true }],
  ] as const)('counts a %s session for the challenge of that context only', async (context, seed) => {
    const matching = await challenge(context, 3);
    const regular = await challenge('SESSION', 3);
    await pass(await ready(seed));
    expect((await participation(matching)).progress_value).toBe(1);
    expect((await participation(regular)).progress_value).toBe(0);
  });

  it('adds a lesson of the course unlocked by the package, creating the enrolment', async () => {
    const cls = await classOf(standard);
    await pass(await ready({ classId: cls }));
    expect(await enrollments()).toEqual([
      {
        course_id: foundation.id,
        status: 'IN_PROGRESS',
        lessons_completed: 1,
        confirmed_by: null,
        completed_at: null,
      },
    ]);
    await pass(await ready({ type: 'WORKSHOP', start: '2026-11-02T13:00:00.000Z' }));
    expect((await enrollments())[0].lessons_completed).toBe(2);
  });

  it('falls back to the course of the class for a package without one', async () => {
    const m = await newMember('GT_3M');
    await pass(await ready({ classId: await classOf(standard) }, m.userId), m.userId);
    expect(await enrollments(m.userId)).toEqual([
      expect.objectContaining({ course_id: standard, lessons_completed: 1 }),
    ]);
  });

  it.each(['GT_1M', 'HSSV'])('a %s package does not count towards a course', async (code) => {
    const m = await newMember(code);
    await pass(await ready({ classId: await classOf(standard) }, m.userId), m.userId);
    expect(await enrollments(m.userId)).toEqual([]);
  });

  it('does nothing when neither the package nor the class has a course', async () => {
    const m = await newMember('GT_6M');
    await pass(await ready({ classId: await classOf(null) }, m.userId), m.userId);
    const lone = await newMember('GT_12M');
    await pass(await ready({}, lone.userId), lone.userId);
    expect(await enrollments(m.userId)).toEqual([]);
    expect(await enrollments(lone.userId)).toEqual([]);
  });

  it('completes the course on its last lesson, once', async () => {
    await enrol('IN_PROGRESS', foundation.total - 2);
    await pass(await ready());
    expect((await enrollments())[0]).toMatchObject({
      status: 'IN_PROGRESS',
      lessons_completed: foundation.total - 1,
    });
    expect(finished.filter((e) => e.memberId === member.userId)).toEqual([]);

    await pass(await ready({ type: 'WORKSHOP', start: '2026-11-02T13:00:00.000Z' }));
    const [done] = await enrollments();
    expect(done).toMatchObject({
      status: 'COMPLETED',
      lessons_completed: foundation.total,
      confirmed_by: coach.userId,
    });
    expect(done.completed_at?.toISOString()).toBe(EVENING);
    expect(finished.filter((e) => e.memberId === member.userId)).toEqual([
      expect.objectContaining({ courseId: foundation.id, courseName: expect.any(String) }),
    ]);
    const audit = await ownerQuery(
      `SELECT 1 FROM audit_logs WHERE action = 'COURSE_COMPLETED' AND after_data->>'memberId' = $1`,
      [member.userId],
    );
    expect(audit).toHaveLength(1);

    await pass(await ready({ type: 'WORKSHOP', start: '2026-11-02T14:00:00.000Z' }));
    expect(await enrollments()).toEqual([done]);
    expect(finished.filter((e) => e.memberId === member.userId)).toHaveLength(1);
  });

  it('starts a new enrolment after a dropped one', async () => {
    await enrol('DROPPED', 10);
    await pass(await ready());
    expect((await enrollments()).map((e) => [e.status, e.lessons_completed])).toEqual([
      ['DROPPED', 10],
      ['IN_PROGRESS', 1],
    ]);
  });

  it('opens the rank that was waiting for the course', async () => {
    const rank = async () =>
      (
        await ownerQuery<{ rank_order: number }>(
          `SELECT r.rank_order FROM members m JOIN ranks r ON r.id = m.current_rank_id WHERE m.user_id = $1`,
          [member.userId],
        )
      )[0].rank_order;
    const grant = (dp: number) =>
      ctx.tx(() =>
        ctx.services.points.manualAdjust({
          memberId: member.userId,
          dpDelta: dp,
          reason: 'seed',
          by: adminId,
          confirmed: true,
        }),
      );
    at('2027-01-15T10:00:00.000Z');
    await grant(500);
    expect(await rank()).toBe(2);
    const later = '2027-06-07T11:00:00.000Z';
    at(later);
    await grant(2000);
    // Enough DP and time, but the course is not finished.
    expect(await rank()).toBe(2);
    await enrol('IN_PROGRESS', foundation.total - 1);
    const token = (await login(ctx.api, coach.phone)).token;
    await pass(await ready({ start: later }), member.userId, token);
    expect(await rank()).toBe(3);
  });

  it('rolls the confirmation back when a listener fails', async () => {
    vi.spyOn(ctx.services.challenges, 'recordConfirmedAttendance').mockRejectedValue(new Error('boom'));
    const id = await ready();
    const res = await review(id, { present: true, completionPercent: 80 });
    expect(res.status).toBe(500);
    const [row] = await ownerQuery<{ attendance_status: string }>(
      `SELECT attendance_status FROM attendances WHERE session_id = $1`,
      [id],
    );
    expect(row.attendance_status).toBe('AWAITING_COACH');
    expect(
      await ownerQuery(`SELECT 1 FROM point_transactions WHERE member_id = $1`, [member.userId]),
    ).toEqual([]);
    expect(await enrollments()).toEqual([]);
  });

  it('works for every learner of a bulk review', async () => {
    const other = await newMember();
    const id = await ready();
    await ownerQuery(
      `INSERT INTO attendances (tenant_id, session_id, member_id, membership_id, checkin_at, attendance_status)
       SELECT $1, $2, $3, id, $4, 'AWAITING_COACH' FROM memberships WHERE member_id = $3`,
      [ctx.tenantId, id, other.userId, START],
    );
    const res = await ctx.api
      .post(`/api/v1/coach/sessions/${id}/attendances/bulk`)
      .set(bearer(coach.token))
      .send({ memberIds: [member.userId, other.userId], present: true, completionPercent: 90 });
    expect(res.body.data.summary.reviewed).toBe(2);
    for (const memberId of [member.userId, other.userId]) {
      expect(eventsOf(memberId)).toHaveLength(1);
      expect((await enrollments(memberId))[0].lessons_completed).toBe(1);
    }
  });
});
