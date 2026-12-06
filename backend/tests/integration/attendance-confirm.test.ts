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

// Mon 2026-11-02, session 18:00-19:00 local (UTC+7).
const START = '2026-11-02T11:00:00.000Z';
const DURING = '2026-11-02T11:10:00.000Z';

interface SessionSeed {
  coachId?: string;
  start?: string;
  type?: 'GROUP' | 'PT' | 'ACADEMY' | 'WORKSHOP';
  isExam?: boolean;
  grace?: number;
  maxDp?: number;
}

describe('attendance: ATT-04 completion and awards', () => {
  let ctx: TestContext;
  let coach: { token: string; userId: string };
  let coach2: { token: string; userId: string };
  let adminId: string;
  let q1: string;
  let packageTypeId: string;
  let member: { token: string; userId: string };

  const at = (iso: string) => setClock(fixedClock(new Date(iso)));

  async function newMember() {
    const m = await registerMember(ctx.api);
    await ownerQuery(
      `INSERT INTO memberships (tenant_id, member_id, package_type_id, start_date, end_date, total_sessions, used_sessions, status)
       VALUES ($1, $2, $3, '2026-10-01', '2027-12-31', 36, 4, 'ACTIVE')`,
      [ctx.tenantId, m.userId, packageTypeId],
    );
    return m;
  }

  async function session(s: SessionSeed = {}) {
    return (
      await ownerQuery<{ id: string }>(
        `INSERT INTO sessions (tenant_id, branch_id, session_type_code, coach_id, title, starts_at, ends_at,
                               is_exam, on_time_grace_minutes, max_dp_override)
         VALUES ($1, $2, $3, $4, 'Boxing tối', $5, $5::timestamptz + interval '1 hour', $6, $7, $8) RETURNING id`,
        [
          ctx.tenantId,
          q1,
          s.type ?? 'GROUP',
          s.coachId ?? coach.userId,
          s.start ?? START,
          s.isExam ?? false,
          s.grace ?? null,
          s.maxDp ?? null,
        ],
      )
    )[0].id;
  }

  /** What a real check-in leaves behind. */
  async function checkIn(sessionId: string, memberId = member.userId, when = START) {
    await ownerQuery(
      `INSERT INTO attendances (tenant_id, session_id, member_id, membership_id, checkin_at, attendance_status)
       SELECT $1, $2, $3, id, $4, 'AWAITING_COACH' FROM memberships WHERE member_id = $3`,
      [ctx.tenantId, sessionId, memberId, when],
    );
  }

  /** A session the member checked into. */
  async function ready(seed: SessionSeed = {}, memberId = member.userId, checkinAt = seed.start ?? START) {
    const id = await session(seed);
    await checkIn(id, memberId, checkinAt);
    return id;
  }

  const review = (sessionId: string, body: object, memberId = member.userId, token = coach.token) =>
    ctx.api.put(`/api/v1/coach/sessions/${sessionId}/attendances/${memberId}`).set(bearer(token)).send(body);
  const pass = (sessionId: string, extra: object = {}, memberId = member.userId, token = coach.token) =>
    review(sessionId, { present: true, completionPercent: 80, ...extra }, memberId, token);
  const attitude = { attitude: true, attitudeReason: 'Hỗ trợ bạn tập' };

  const ledger = (memberId = member.userId) =>
    ownerQuery<{
      source: string;
      dp_amount: number;
      marks_amount: number;
      idempotency_key: string;
      created_by: string;
      is_capped: boolean;
    }>(
      `SELECT source, dp_amount, marks_amount, idempotency_key, created_by, is_capped FROM point_transactions
        WHERE member_id = $1 ORDER BY source DESC, created_at`,
      [memberId],
    );
  const balance = async (memberId = member.userId) =>
    (
      await ownerQuery<{ dp_balance: number; marks_balance: number; last_completed_session_at: Date | null }>(
        `SELECT dp_balance, marks_balance, last_completed_session_at FROM members WHERE user_id = $1`,
        [memberId],
      )
    )[0];
  const row = async (sessionId: string, memberId = member.userId) =>
    (
      await ownerQuery<{
        id: string;
        attendance_status: string;
        completion_percent: number | null;
        completed_on: string | null;
        counts_daily_limit: boolean;
        dp_awarded: number;
        marks_awarded: number;
        attitude_granted: boolean;
        attitude_reason: string | null;
      }>(
        `SELECT id, attendance_status, completion_percent, to_char(completed_on, 'YYYY-MM-DD') AS completed_on,
                counts_daily_limit, dp_awarded, marks_awarded, attitude_granted, attitude_reason
           FROM attendances WHERE session_id = $1 AND member_id = $2`,
        [sessionId, memberId],
      )
    )[0];
  const notices = (memberId = member.userId) =>
    ownerQuery<{ event_type: string; body: string }>(
      `SELECT event_type, body FROM notifications
        WHERE user_id = $1 AND event_type IN ('SESSION_COMPLETED', 'BELOW_THRESHOLD', 'ABSENT') ORDER BY created_at`,
      [memberId],
    );
  const configure = (key: string, value: number) =>
    ctx.tx(() => ctx.services.settings.set(key, value, adminId, 'test'));
  const codes = (res: { body: { data: { warnings: { code: string }[] } } }) =>
    res.body.data.warnings.map((w) => w.code);

  beforeAll(async () => {
    ctx = await bootTestApp();
    const staff = async (role: 'COACH' | 'ADMIN') => {
      const s = await createStaff({ role, fullName: role, phone: nextPhone() });
      return { token: (await login(ctx.api, s.phone)).token, userId: s.userId };
    };
    coach = await staff('COACH');
    coach2 = await staff('COACH');
    adminId = (await staff('ADMIN')).userId;
    q1 = (await ownerQuery<{ id: string }>(`SELECT id FROM branches WHERE code = 'Q1'`))[0].id;
    packageTypeId = (
      await ownerQuery<{ id: string }>(`SELECT id FROM package_types WHERE code = 'BOOK_1'`)
    )[0].id;
  });
  beforeEach(async () => {
    at(DURING);
    await ownerQuery(`DELETE FROM system_configs`);
    // Grants are counted per coach across learners: start every test from zero.
    await ownerQuery(`UPDATE attendances SET attitude_granted = false`);
    member = await newMember();
  });
  afterAll(() => resetClock());

  it('passes at the threshold: DP V2 points, Marks, ledger, notice and audit', async () => {
    const id = await ready();
    const res = await review(id, { present: true, completionPercent: 70 });
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({
      status: 'CONFIRMED_PASS',
      completionPercent: 70,
      dpAwarded: 55,
      marksAwarded: 5,
      attitudeGranted: false,
      warnings: [],
    });
    const saved = await row(id);
    expect(saved).toMatchObject({ completed_on: '2026-11-02', counts_daily_limit: true, dp_awarded: 55 });
    expect(await ledger()).toEqual([
      {
        source: 'SESSION',
        dp_amount: 55,
        marks_amount: 5,
        idempotency_key: `${ctx.tenantId}:attendance:${saved.id}`,
        created_by: coach.userId,
        is_capped: false,
      },
    ]);
    expect(await balance()).toMatchObject({ dp_balance: 55, marks_balance: 5 });
    expect((await balance()).last_completed_session_at?.toISOString()).toBe(START);
    expect(await notices()).toEqual([
      { event_type: 'SESSION_COMPLETED', body: expect.stringContaining('55 DP') },
    ]);
    const audit = await ownerQuery<{ after_data: { dp: number; completionPercent: number } }>(
      `SELECT after_data FROM audit_logs WHERE action = 'ATTENDANCE_REVIEWED' AND entity_id::text = $1`,
      [saved.id],
    );
    expect(audit).toHaveLength(1);
    expect(audit[0].after_data).toMatchObject({ dp: 55, completionPercent: 70 });
  });

  it.each([0, 69])(
    '%i%% is not enough: no points, a notice and the session stays charged',
    async (percent) => {
      const id = await ready();
      const res = await review(id, { present: true, completionPercent: percent });
      expect(res.body.data).toMatchObject({ status: 'CONFIRMED_FAIL', dpAwarded: 0, marksAwarded: 0 });
      expect(await row(id)).toMatchObject({ completion_percent: percent, completed_on: null });
      expect(await ledger()).toEqual([]);
      expect(await notices()).toEqual([
        { event_type: 'BELOW_THRESHOLD', body: expect.stringContaining('70%') },
      ]);
      expect((await balance()).last_completed_session_at).toBeNull();
    },
  );

  it('follows the configured threshold', async () => {
    await configure('points.completion_threshold', 90);
    const id = await ready();
    expect((await review(id, { present: true, completionPercent: 89 })).body.data.status).toBe(
      'CONFIRMED_FAIL',
    );
    expect((await review(id, { present: true, completionPercent: 90 })).body.data.status).toBe(
      'CONFIRMED_PASS',
    );
  });

  it('awards once when a failed review is corrected to a pass', async () => {
    const id = await ready();
    await review(id, { present: true, completionPercent: 50 });
    expect((await pass(id)).body.data.dpAwarded).toBe(55);
    expect(await ledger()).toHaveLength(1);
  });

  it('answers a repeated confirmation with the recorded result and refuses any other change', async () => {
    const id = await ready();
    const first = await pass(id, { note: 'Tốt' });
    const again = await pass(id, { note: 'Tốt' });
    expect(again.status).toBe(200);
    expect(again.body.data).toEqual(first.body.data);
    const omittedNote = await pass(id);
    expect(omittedNote.status).toBe(200);
    for (const body of [
      { present: true, completionPercent: 90 },
      { present: true, completionPercent: 50 },
      { present: true, completionPercent: 80, note: 'Khác' },
      { present: false },
    ]) {
      const res = await review(id, body);
      expect(res.status).toBe(409);
      expect(res.body.error.code).toBe('ATTENDANCE_ALREADY_PASSED');
    }
    const late = await pass(id, attitude);
    expect(codes(late)).toEqual(['ATTITUDE_NOT_GRANTED']);
    expect(await ledger()).toHaveLength(1);
    expect(await notices()).toHaveLength(1);
  });

  it('two confirmations at once post one award', async () => {
    const id = await ready();
    const results = await Promise.all([pass(id, attitude), pass(id, attitude)]);
    expect(results.map((r) => r.status)).toEqual([200, 200]);
    expect((await ledger()).map((t) => t.source)).toEqual(['SESSION', 'ATTITUDE']);
    expect(await balance()).toMatchObject({ dp_balance: 60, marks_balance: 10 });
  });

  it.each([
    ['exactly at the start', START, undefined, undefined, 55],
    ['one millisecond late', '2026-11-02T11:00:00.001Z', undefined, undefined, 50],
    ['within the configured grace', '2026-11-02T11:05:00.000Z', 5, undefined, 55],
    ['after the configured grace', '2026-11-02T11:05:00.001Z', 5, undefined, 50],
    ["within the session's own grace", '2026-11-02T11:08:00.000Z', 0, 10, 55],
    ["after the session's own grace", '2026-11-02T11:08:00.000Z', 30, 5, 50],
  ])('on-time points: checked in %s', async (_name, checkinAt, configured, own, dp) => {
    if (configured !== undefined) await configure('attendance.on_time_grace_minutes', configured);
    const id = await ready({ grace: own }, member.userId, checkinAt);
    expect((await pass(id)).body.data.dpAwarded).toBe(dp);
  });

  it.each([
    ['PT', undefined, 60],
    ['WORKSHOP', undefined, 75],
    ['WORKSHOP', 100, 95],
  ] as const)('a %s session (maximum %s) earns %i DP on time', async (type, maxDp, dp) => {
    const id = await ready({ type, maxDp });
    expect((await pass(id)).body.data).toMatchObject({ dpAwarded: dp, marksAwarded: 5 });
  });

  it.each([
    ['an Academy session', { type: 'ACADEMY' as const }],
    ['an exam session', { isExam: true }],
  ])('%s passes without session points but may earn attitude', async (_name, seed) => {
    const id = await ready(seed);
    const res = await pass(id);
    expect(res.body.data).toMatchObject({ status: 'CONFIRMED_PASS', dpAwarded: 0, marksAwarded: 0 });
    expect(codes(res)).toEqual(['ACADEMY_POINTS_PENDING']);
    expect(await ledger()).toEqual([]);
    expect(await notices()).toEqual([]);

    const other = await newMember();
    const second = await ready(seed, other.userId);
    expect((await pass(second, attitude, other.userId)).body.data).toMatchObject({
      dpAwarded: 5,
      marksAwarded: 5,
      attitudeGranted: true,
    });
    expect((await ledger(other.userId)).map((t) => t.source)).toEqual(['ATTITUDE']);
  });

  it('adds attitude as its own ledger row', async () => {
    const id = await ready();
    const res = await pass(id, attitude);
    expect(res.body.data).toMatchObject({
      dpAwarded: 60,
      marksAwarded: 10,
      attitudeGranted: true,
      warnings: [],
    });
    expect(await row(id)).toMatchObject({ attitude_granted: true, attitude_reason: 'Hỗ trợ bạn tập' });
    const rows = await ledger();
    expect(rows.map((t) => [t.source, t.dp_amount, t.marks_amount])).toEqual([
      ['SESSION', 55, 5],
      ['ATTITUDE', 5, 5],
    ]);
    expect(rows[1].idempotency_key).toBe(
      `${ctx.tenantId}:attendance:${(await row(id)).id}`.replace('attendance:', 'attitude:'),
    );
  });

  it('keeps the review but refuses attitude below the threshold', async () => {
    const id = await ready();
    const res = await review(id, { present: true, completionPercent: 50, ...attitude });
    expect(res.body.data).toMatchObject({ status: 'CONFIRMED_FAIL', attitudeGranted: false });
    expect(codes(res)).toEqual(['ATTITUDE_REQUIRES_PASS']);
    expect(await ledger()).toEqual([]);
  });

  it('limits attitude grants per coach per day and per month', async () => {
    await configure('points.coach_attitude_limit_per_day', 1);
    await configure('points.coach_attitude_limit_per_month', 2);
    const grant = async (start: string, token = coach.token, coachId = coach.userId) => {
      at(start);
      const m = await newMember();
      const id = await ready({ start, coachId }, m.userId);
      const res = await pass(id, attitude, m.userId, token);
      expect(res.body.data.status).toBe('CONFIRMED_PASS');
      return res;
    };
    expect((await grant(START)).body.data.attitudeGranted).toBe(true);
    const overDay = await grant('2026-11-02T13:00:00.000Z');
    expect(overDay.body.data).toMatchObject({ attitudeGranted: false, dpAwarded: 55 });
    expect(codes(overDay)).toEqual(['COACH_ATTITUDE_LIMIT']);
    // Another coach has their own allowance.
    expect(
      (await grant('2026-11-02T15:00:00.000Z', coach2.token, coach2.userId)).body.data.attitudeGranted,
    ).toBe(true);
    // 00:30 local the next day: a new daily allowance.
    expect((await grant('2026-11-02T17:30:00.000Z')).body.data.attitudeGranted).toBe(true);
    // Third grant of the month.
    expect((await grant('2026-11-04T11:00:00.000Z')).body.data.attitudeGranted).toBe(false);
    expect((await grant('2026-12-01T11:00:00.000Z')).body.data.attitudeGranted).toBe(true);
  });

  it('two grants at once cannot pass the coach limit', async () => {
    await configure('points.coach_attitude_limit_per_day', 1);
    const a = await newMember();
    const b = await newMember();
    const first = await ready({}, a.userId);
    const second = await ready({}, b.userId);
    const results = await Promise.all([pass(first, attitude, a.userId), pass(second, attitude, b.userId)]);
    expect(results.map((r) => r.status)).toEqual([200, 200]);
    expect(results.filter((r) => r.body.data.attitudeGranted)).toHaveLength(1);
  });

  it('counts one regular session per day: the second passes without points or attitude', async () => {
    at('2026-11-02T16:00:00.000Z');
    const first = await ready();
    const second = await ready({ start: '2026-11-02T13:00:00.000Z' });
    await pass(first);
    const res = await pass(second, attitude);
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({
      status: 'CONFIRMED_PASS',
      dpAwarded: 0,
      marksAwarded: 0,
      attitudeGranted: false,
    });
    expect(codes(res)).toEqual(['DAILY_LIMIT_REACHED']);
    expect(await row(second)).toMatchObject({ completed_on: '2026-11-02', counts_daily_limit: false });
    expect(await ledger()).toHaveLength(1);
    expect(await notices()).toHaveLength(1);
  });

  it('uses the local date of the session for the daily limit', async () => {
    at('2026-11-02T18:00:00.000Z');
    const lateEvening = await ready({ start: '2026-11-02T16:30:00.000Z' });
    const afterMidnight = await ready({ start: '2026-11-02T17:30:00.000Z' });
    await pass(lateEvening);
    expect((await pass(afterMidnight)).body.data).toMatchObject({ dpAwarded: 55, marksAwarded: 5 });
    expect((await row(afterMidnight)).completed_on).toBe('2026-11-03');
  });

  it('lets an event add DP on top of the regular session, but session Marks only once a day', async () => {
    at('2026-11-02T16:00:00.000Z');
    const group = await ready();
    const workshop = await ready({ type: 'WORKSHOP', start: '2026-11-02T13:00:00.000Z' });
    await pass(group);
    expect((await pass(workshop)).body.data).toMatchObject({ dpAwarded: 75, marksAwarded: 0, warnings: [] });

    const other = await newMember();
    const workshopFirst = await ready({ type: 'WORKSHOP', start: '2026-11-02T14:00:00.000Z' }, other.userId);
    const groupAfter = await ready({ start: '2026-11-02T15:00:00.000Z' }, other.userId);
    expect((await pass(workshopFirst, {}, other.userId)).body.data.marksAwarded).toBe(5);
    expect((await pass(groupAfter, {}, other.userId)).body.data).toMatchObject({
      dpAwarded: 55,
      marksAwarded: 0,
    });
  });

  it('two coaches confirming the same day at once count one session', async () => {
    at('2026-11-02T16:00:00.000Z');
    const mine = await ready();
    const theirs = await ready({ coachId: coach2.userId, start: '2026-11-02T13:00:00.000Z' });
    const results = await Promise.all([pass(mine), pass(theirs, {}, member.userId, coach2.token)]);
    expect(results.map((r) => r.status)).toEqual([200, 200]);
    expect(results.map((r) => r.body.data.dpAwarded).sort()).toEqual([0, 55]);
    expect(await ledger()).toHaveLength(1);
  });

  it('streak counts training days, not sessions', async () => {
    at('2026-11-02T16:00:00.000Z');
    await pass(await ready());
    await pass(await ready({ start: '2026-11-02T13:00:00.000Z' }));
    await ownerQuery(`UPDATE members SET current_streak_weeks = 2 WHERE user_id = $1`, [member.userId]);
    const summary = await ctx.tx(() => ctx.services.streak.summary(member.userId));
    expect(summary.sessionsThisWeek).toBe(1);
    const warned = await ctx.tx(() => ctx.services.streak.warnAtRiskMembers());
    expect(warned).toContain(`${member.userId}: WARNED`);
  });

  it('respects the monthly DP cap and still records the pass', async () => {
    await configure('points.dp_monthly_cap', 30);
    const id = await ready();
    expect((await pass(id)).body.data).toMatchObject({
      status: 'CONFIRMED_PASS',
      dpAwarded: 30,
      marksAwarded: 5,
    });
    expect((await ledger())[0]).toMatchObject({ dp_amount: 30, is_capped: true });
  });

  it('promotes the learner when the session DP reaches the next rank', async () => {
    // Far enough ahead for the one month spent at the first rank.
    const later = '2027-03-01T11:00:00.000Z';
    await ctx.tx(() =>
      ctx.services.points.manualAdjust({
        memberId: member.userId,
        dpDelta: 460,
        reason: 'seed',
        by: adminId,
      }),
    );
    const rank = async () =>
      (
        await ownerQuery<{ rank_order: number }>(
          `SELECT r.rank_order FROM members m JOIN ranks r ON r.id = m.current_rank_id WHERE m.user_id = $1`,
          [member.userId],
        )
      )[0].rank_order;
    expect(await rank()).toBe(1);
    at(later);
    const id = await ready({ start: later });
    // The access token was issued on the real clock; log the coach in again on the test clock.
    const phone = (
      await ownerQuery<{ phone: string }>(`SELECT phone FROM users WHERE id = $1`, [coach.userId])
    )[0].phone;
    const token = (await login(ctx.api, phone)).token;
    expect((await pass(id, {}, member.userId, token)).status).toBe(200);
    expect(await rank()).toBe(2);
  });

  it.each([
    [{ present: true }, 'completionPercent'],
    [{ present: true, completionPercent: -1 }, 'completionPercent'],
    [{ present: true, completionPercent: 101 }, 'completionPercent'],
    [{ present: true, completionPercent: 70.5 }, 'completionPercent'],
    [{ present: true, completionPercent: '80' }, 'completionPercent'],
    [{ present: true, completionPercent: null }, 'completionPercent'],
    [{ present: false, completionPercent: 80 }, 'completionPercent'],
    [{ present: false, attitude: true, attitudeReason: 'x' }, 'attitude'],
    [{ present: true, completionPercent: 80, attitude: 'yes' }, 'attitude'],
    [{ present: true, completionPercent: 80, attitude: true }, 'attitudeReason'],
    [{ present: true, completionPercent: 80, attitude: true, attitudeReason: '   ' }, 'attitudeReason'],
    [
      { present: true, completionPercent: 80, attitude: true, attitudeReason: 'a'.repeat(201) },
      'attitudeReason',
    ],
  ])('rejects %o', async (body, field) => {
    const id = await ready();
    const res = await review(id, body);
    expect(res.status).toBe(400);
    expect(res.body.error.details.map((d: { path: string }) => d.path)).toContain(field);
    expect((await row(id)).attendance_status).toBe('AWAITING_COACH');
  });

  it('accepts a reason of 200 characters and 100%', async () => {
    const id = await ready();
    const reason = 'ă'.repeat(200);
    const res = await review(id, {
      present: true,
      completionPercent: 100,
      attitude: true,
      attitudeReason: reason,
    });
    expect(res.status).toBe(200);
    expect((await row(id)).attitude_reason).toBe(reason);
  });
});
