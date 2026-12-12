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

const PATH = '/api/v1/coach/attitude-quota';
// Mon 2026-11-02, session 18:00-19:00 local (UTC+7).
const START = '2026-11-02T11:00:00.000Z';
const DURING = '2026-11-02T11:10:00.000Z';

describe('attendance: ATD-04 coach attitude quota', () => {
  let ctx: TestContext;
  let coach: { token: string; userId: string };
  let coach2: { token: string; userId: string };
  let reception: { token: string };
  let admin: { token: string; userId: string };
  let q1: string;
  let packageTypeId: string;
  let member: { token: string; userId: string };

  const at = (iso: string) => setClock(fixedClock(new Date(iso)));
  const configure = (key: string, value: number) =>
    ctx.tx(() => ctx.services.settings.set(key, value, admin.userId, 'test'));
  const quota = async (token = coach.token) => {
    const res = await ctx.api.get(PATH).set(bearer(token));
    expect(res.status).toBe(200);
    return res.body.data;
  };

  /** A learner of a session that started at `start`, confirmed at the current fake time with attitude. */
  async function grant(start: string, token = coach.token, coachId = coach.userId, attitude = true) {
    const m = await registerMember(ctx.api);
    await ownerQuery(
      `INSERT INTO memberships (tenant_id, member_id, package_type_id, start_date, end_date, total_sessions, used_sessions, status)
       VALUES ($1, $2, $3, '2026-10-01', '2027-12-31', 36, 4, 'ACTIVE')`,
      [ctx.tenantId, m.userId, packageTypeId],
    );
    const sessionId = (
      await ownerQuery<{ id: string }>(
        `INSERT INTO sessions (tenant_id, branch_id, session_type_code, coach_id, title, starts_at, ends_at)
         VALUES ($1, $2, 'GROUP', $3, 'Boxing tối', $4, $4::timestamptz + interval '1 hour') RETURNING id`,
        [ctx.tenantId, q1, coachId, start],
      )
    )[0].id;
    await ownerQuery(
      `INSERT INTO attendances (tenant_id, session_id, member_id, membership_id, checkin_at, attendance_status)
       SELECT $1, $2, $3, id, $4, 'AWAITING_COACH' FROM memberships WHERE member_id = $3`,
      [ctx.tenantId, sessionId, m.userId, start],
    );
    return ctx.api
      .put(`/api/v1/coach/sessions/${sessionId}/attendances/${m.userId}`)
      .set(bearer(token))
      .send({
        present: true,
        completionPercent: 80,
        ...(attitude ? { attitude: true, attitudeReason: 'Hỗ trợ bạn tập' } : {}),
      });
  }

  beforeAll(async () => {
    ctx = await bootTestApp();
    const staff = async (role: 'COACH' | 'ADMIN' | 'RECEPTIONIST') => {
      const s = await createStaff({ role, fullName: role, phone: nextPhone() });
      return { token: (await login(ctx.api, s.phone)).token, userId: s.userId };
    };
    coach = await staff('COACH');
    coach2 = await staff('COACH');
    reception = await staff('RECEPTIONIST');
    admin = await staff('ADMIN');
    q1 = (await ownerQuery<{ id: string }>(`SELECT id FROM branches WHERE code = 'Q1'`))[0].id;
    packageTypeId = (
      await ownerQuery<{ id: string }>(`SELECT id FROM package_types WHERE code = 'BOOK_1'`)
    )[0].id;
    member = await registerMember(ctx.api);
  });
  beforeEach(async () => {
    at(DURING);
    await ownerQuery(`DELETE FROM system_configs`);
    // Grants are counted per coach across tests: start every test from zero.
    await ownerQuery(`UPDATE attendances SET attitude_granted = false`);
  });
  afterAll(() => resetClock());

  it('starts with the configured limits and nothing used', async () => {
    expect(await quota()).toEqual({
      date: '2026-11-02',
      day: { limit: 12, used: 0, remaining: 12 },
      month: { limit: 120, used: 0, remaining: 120 },
    });
  });

  it('counts each grant, only the coach own', async () => {
    expect((await grant(START)).body.data.attitudeGranted).toBe(true);
    expect((await grant(START)).body.data.attitudeGranted).toBe(true);
    expect((await grant(START, coach2.token, coach2.userId)).body.data.attitudeGranted).toBe(true);
    expect(await quota()).toMatchObject({
      day: { limit: 12, used: 2, remaining: 10 },
      month: { limit: 120, used: 2, remaining: 118 },
    });
    expect(await quota(coach2.token)).toMatchObject({ day: { used: 1, remaining: 11 } });
  });

  it('does not count a confirmation without attitude', async () => {
    await grant(START, coach.token, coach.userId, false);
    const m = await grant(START);
    expect(m.body.data.attitudeGranted).toBe(true);
    expect((await quota()).day.used).toBe(1);
  });

  it('follows the configured limits and never goes below zero', async () => {
    await configure('points.coach_attitude_limit_per_day', 2);
    await configure('points.coach_attitude_limit_per_month', 5);
    await grant(START);
    await grant(START);
    expect(await quota()).toMatchObject({
      day: { limit: 2, used: 2, remaining: 0 },
      month: { limit: 5, used: 2, remaining: 3 },
    });
    // The limit is lowered below what was already used.
    await configure('points.coach_attitude_limit_per_day', 1);
    expect((await quota()).day).toEqual({ limit: 1, used: 2, remaining: 0 });
  });

  it('agrees with the grant itself: with nothing left the next one is refused and the quota stays', async () => {
    await configure('points.coach_attitude_limit_per_day', 1);
    expect((await grant(START)).body.data.attitudeGranted).toBe(true);
    expect((await quota()).day.remaining).toBe(0);
    const refused = await grant(START);
    expect(refused.body.data.attitudeGranted).toBe(false);
    expect(refused.body.data.warnings.map((w: { code: string }) => w.code)).toEqual(['COACH_ATTITUDE_LIMIT']);
    expect(await quota()).toMatchObject({ day: { used: 1, remaining: 0 }, month: { used: 1 } });
  });

  it('starts a new day at midnight local time, keeping the month', async () => {
    at('2026-11-02T16:59:59.000Z'); // 23:59:59 on 2 November
    await grant('2026-11-02T16:00:00.000Z');
    expect(await quota()).toMatchObject({
      date: '2026-11-02',
      day: { used: 1, remaining: 11 },
      month: { used: 1 },
    });
    at('2026-11-02T17:00:00.000Z'); // 00:00:00 on 3 November
    expect(await quota()).toMatchObject({
      date: '2026-11-03',
      day: { used: 0, remaining: 12 },
      month: { used: 1, remaining: 119 },
    });
  });

  it('starts a new month at midnight local time on the 1st', async () => {
    at('2026-11-30T16:59:59.000Z'); // 23:59:59 on 30 November
    await grant('2026-11-30T16:00:00.000Z');
    expect(await quota()).toMatchObject({ date: '2026-11-30', month: { used: 1, remaining: 119 } });
    at('2026-11-30T17:00:00.000Z'); // 00:00:00 on 1 December
    expect(await quota()).toEqual({
      date: '2026-12-01',
      day: { limit: 12, used: 0, remaining: 12 },
      month: { limit: 120, used: 0, remaining: 120 },
    });
  });

  it('401 without a token, 403 for a learner, reception and an admin', async () => {
    expect((await ctx.api.get(PATH)).status).toBe(401);
    for (const token of [member.token, reception.token, admin.token]) {
      expect((await ctx.api.get(PATH).set(bearer(token))).status).toBe(403);
    }
  });
});
