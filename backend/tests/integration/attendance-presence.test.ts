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

describe('attendance: ATT-03 coach marks present / absent', () => {
  let ctx: TestContext;
  let coach: string;
  let coachId: string;
  let otherCoach: string;
  let head: string;
  let headId: string;
  let reception: string;
  let admin: string;
  let member: { token: string; userId: string };
  let outsider: string;
  let packageTypeId: string;
  let packageId: string;
  let classId: string;
  let sessionId: string;
  let q1: string;

  const at = (iso: string) => setClock(fixedClock(new Date(iso)));
  const url = (sid = sessionId, mid = member.userId) => `/api/v1/coach/sessions/${sid}/attendances/${mid}`;
  const review = (body: object, token = coach, sid = sessionId, mid = member.userId) =>
    ctx.api.put(url(sid, mid)).set(bearer(token)).send(body);

  async function session(
    owner: string,
    startIso = START,
    status = 'SCHEDULED',
    cls: string | null = classId,
  ) {
    return (
      await ownerQuery<{ id: string }>(
        `INSERT INTO sessions (tenant_id, class_id, branch_id, session_type_code, coach_id, title, starts_at, ends_at, status)
         VALUES ($1, $2, $3, 'GROUP', $4, 'Boxing tối', $5, $5::timestamptz + interval '1 hour', $6) RETURNING id`,
        [ctx.tenantId, cls, q1, owner, startIso, status],
      )
    )[0].id;
  }
  /** What a real check-in leaves behind: the row waits for the coach and the package is charged. */
  async function checkedIn(sid = sessionId) {
    await ownerQuery(
      `INSERT INTO attendances (tenant_id, session_id, member_id, membership_id, checkin_at, attendance_status)
       VALUES ($1, $2, $3, $4, $5, 'AWAITING_COACH')`,
      [ctx.tenantId, sid, member.userId, packageId, START],
    );
    await ownerQuery(`UPDATE memberships SET used_sessions = used_sessions + 1 WHERE id = $1`, [packageId]);
  }
  const row = async (sid = sessionId) =>
    (
      await ownerQuery<{
        attendance_status: string;
        coach_note: string | null;
        confirmed_by: string | null;
        confirmed_at: Date | null;
      }>(
        `SELECT attendance_status, coach_note, confirmed_by, confirmed_at FROM attendances WHERE session_id = $1 AND member_id = $2`,
        [sid, member.userId],
      )
    )[0];
  const pack = async () =>
    (
      await ownerQuery<{ used_sessions: number; status: string }>(
        `SELECT used_sessions, status FROM memberships WHERE id = $1`,
        [packageId],
      )
    )[0];
  const count = async (query: string) =>
    Number((await ownerQuery<{ n: string }>(query, [member.userId]))[0].n);
  const audits = () =>
    count(
      `SELECT count(*) AS n FROM audit_logs al JOIN attendances a ON a.id::text = al.entity_id::text
        WHERE al.action = 'ATTENDANCE_REVIEWED' AND a.member_id = $1`,
    );
  const absentNotices = () =>
    count(`SELECT count(*) AS n FROM notifications WHERE user_id = $1 AND event_type = 'ABSENT'`);

  beforeAll(async () => {
    ctx = await bootTestApp();
    const staff = async (role: 'COACH' | 'HEAD_COACH' | 'RECEPTIONIST' | 'ADMIN') => {
      const s = await createStaff({ role, fullName: role, phone: nextPhone() });
      return { token: (await login(ctx.api, s.phone)).token, userId: s.userId };
    };
    ({ token: coach, userId: coachId } = await staff('COACH'));
    otherCoach = (await staff('COACH')).token;
    ({ token: head, userId: headId } = await staff('HEAD_COACH'));
    reception = (await staff('RECEPTIONIST')).token;
    admin = (await staff('ADMIN')).token;
    member = await registerMember(ctx.api);
    outsider = (await registerMember(ctx.api)).userId;
    q1 = (await ownerQuery<{ id: string }>(`SELECT id FROM branches WHERE code = 'Q1'`))[0].id;
    packageTypeId = (
      await ownerQuery<{ id: string }>(`SELECT id FROM package_types WHERE code = 'BOOK_1'`)
    )[0].id;
    classId = (
      await ownerQuery<{ id: string }>(
        `INSERT INTO classes (tenant_id, branch_id, name, session_type_code, weekdays, start_time, duration_minutes, default_coach_id)
         VALUES ($1, $2, 'Boxing tối', 'GROUP', '{1}', '18:00', 60, $3) RETURNING id`,
        [ctx.tenantId, q1, coachId],
      )
    )[0].id;
    await ownerQuery(
      `INSERT INTO class_enrollments (tenant_id, class_id, member_id, start_date) VALUES ($1, $2, $3, '2026-10-01')`,
      [ctx.tenantId, classId, member.userId],
    );
  });

  beforeEach(async () => {
    at(DURING);
    await ownerQuery(`DELETE FROM attendances WHERE member_id = $1`, [member.userId]);
    await ownerQuery(`DELETE FROM notifications WHERE user_id = $1`, [member.userId]);
    await ownerQuery(`DELETE FROM sessions WHERE title = 'Boxing tối'`);
    await ownerQuery(`DELETE FROM memberships WHERE member_id = $1`, [member.userId]);
    packageId = (
      await ownerQuery<{ id: string }>(
        `INSERT INTO memberships (tenant_id, member_id, package_type_id, start_date, end_date, total_sessions, used_sessions, status)
         VALUES ($1, $2, $3, '2026-10-01', '2026-12-31', 36, 4, 'ACTIVE') RETURNING id`,
        [ctx.tenantId, member.userId, packageTypeId],
      )
    )[0].id;
    sessionId = await session(coachId);
  });
  afterAll(() => resetClock());

  it('401 anonymous, 403 learner / receptionist / admin', async () => {
    expect((await ctx.api.put(url()).send({ present: false })).status).toBe(401);
    for (const token of [member.token, reception, admin]) {
      expect((await review({ present: false }, token)).status).toBe(403);
    }
    expect(await row()).toBeUndefined();
  });

  it("404 for another coach's session, an unknown session and a learner outside the session", async () => {
    expect((await review({ present: false }, otherCoach)).status).toBe(404);
    expect((await review({ present: false }, coach, '00000000-0000-4000-8000-000000000000')).status).toBe(
      404,
    );
    const res = await review({ present: false }, coach, sessionId, outsider);
    expect(res.status).toBe(404);
    expect(res.body.error.code).toBe('MEMBER_NOT_IN_SESSION');
  });

  it('a head coach reviews the sessions they teach', async () => {
    const own = await session(headId, '2026-11-02T10:00:00.000Z');
    expect((await review({ present: false }, head, own)).status).toBe(200);
    expect((await review({ present: false }, head)).status).toBe(404);
  });

  it('opens exactly at the start time', async () => {
    at('2026-11-02T10:59:59.999Z');
    const early = await review({ present: false });
    expect(early.status).toBe(422);
    expect(early.body.error.code).toBe('SESSION_NOT_STARTED');
    at(START);
    expect((await review({ present: false })).status).toBe(200);
  });

  it('refuses a cancelled session', async () => {
    const cancelled = await session(coachId, START, 'CANCELLED', null);
    await ownerQuery(`INSERT INTO attendances (tenant_id, session_id, member_id) VALUES ($1, $2, $3)`, [
      ctx.tenantId,
      cancelled,
      member.userId,
    ]);
    const res = await review({ present: false }, coach, cancelled);
    expect(res.status).toBe(422);
    expect(res.body.error.code).toBe('SESSION_CANCELLED');
  });

  it('marks a learner without a check-in absent: no refund, one notice, one audit row', async () => {
    const res = await review({ present: false });
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({
      memberId: member.userId,
      status: 'ABSENT',
      checkinAt: null,
      dpAwarded: 0,
      marksAwarded: 0,
      sessionRefunded: false,
    });
    expect(await row()).toMatchObject({ attendance_status: 'ABSENT', confirmed_by: coachId });
    expect((await row()).confirmed_at?.toISOString()).toBe(DURING);
    expect((await pack()).used_sessions).toBe(4);
    expect(await absentNotices()).toBe(1);
    expect(await audits()).toBe(1);
  });

  it('cannot mark a learner present without a check-in and leaves no row behind', async () => {
    const res = await review({ present: true });
    expect(res.status).toBe(422);
    expect(res.body.error.code).toBe('ATTENDANCE_NOT_CHECKED_IN');
    expect(await row()).toBeUndefined();
  });

  it('gives the package session back once, however often the coach repeats it', async () => {
    await checkedIn();
    expect((await pack()).used_sessions).toBe(5);
    const first = await review({ present: false });
    expect(first.body.data.sessionRefunded).toBe(true);
    expect((await pack()).used_sessions).toBe(4);
    const again = await review({ present: false });
    expect(again.status).toBe(200);
    expect(again.body.data.sessionRefunded).toBe(false);
    expect((await pack()).used_sessions).toBe(4);
    expect(await audits()).toBe(1);
    expect(await absentNotices()).toBe(1);
  });

  it('two taps at once refund only one session', async () => {
    await checkedIn();
    const results = await Promise.all([review({ present: false }), review({ present: false })]);
    expect(results.map((r) => r.status)).toEqual([200, 200]);
    expect(results.filter((r) => r.body.data.sessionRefunded)).toHaveLength(1);
    expect((await pack()).used_sessions).toBe(4);
  });

  it('charges again when the coach corrects absent to present', async () => {
    await checkedIn();
    await review({ present: false });
    const res = await review({ present: true });
    expect(res.body.data).toMatchObject({ status: 'AWAITING_COACH', sessionRefunded: false });
    expect((await pack()).used_sessions).toBe(5);
    expect(await row()).toMatchObject({ confirmed_by: null, confirmed_at: null });
  });

  it('keeps the learner absent when the package cannot be charged again', async () => {
    await checkedIn();
    await review({ present: false });
    await ownerQuery(`UPDATE memberships SET status = 'EXPIRED' WHERE id = $1`, [packageId]);
    const res = await review({ present: true });
    expect(res.status).toBe(422);
    expect(res.body.error.code).toBe('MEMBERSHIP_NOT_USABLE');
    expect((await row()).attendance_status).toBe('ABSENT');
    expect((await pack()).used_sessions).toBe(4);
  });

  it('reopens a package that was completed by the refunded session', async () => {
    await checkedIn();
    await ownerQuery(`UPDATE memberships SET total_sessions = 5, status = 'COMPLETED' WHERE id = $1`, [
      packageId,
    ]);
    await review({ present: false });
    expect(await pack()).toEqual({ used_sessions: 4, status: 'ACTIVE' });
  });

  it('does not reopen a completed package that has ended or was replaced', async () => {
    await checkedIn();
    await ownerQuery(`UPDATE memberships SET status = 'COMPLETED', end_date = '2026-11-01' WHERE id = $1`, [
      packageId,
    ]);
    await review({ present: false });
    expect(await pack()).toEqual({ used_sessions: 4, status: 'COMPLETED' });

    await review({ present: true }).expect(422);
    await ownerQuery(`UPDATE memberships SET end_date = '2026-12-31', used_sessions = 5 WHERE id = $1`, [
      packageId,
    ]);
    await ownerQuery(`UPDATE attendances SET attendance_status = 'AWAITING_COACH' WHERE member_id = $1`, [
      member.userId,
    ]);
    await ownerQuery(
      `INSERT INTO memberships (tenant_id, member_id, package_type_id, start_date, status) VALUES ($1, $2, $3, '2026-11-01', 'ACTIVE')`,
      [ctx.tenantId, member.userId, packageTypeId],
    );
    await review({ present: false }).expect(200);
    expect(await pack()).toEqual({ used_sessions: 4, status: 'COMPLETED' });
  });

  it('keeps a checked-in learner waiting for the evaluation when marked present', async () => {
    await checkedIn();
    const res = await review({ present: true });
    expect(res.body.data).toMatchObject({ status: 'AWAITING_COACH', sessionRefunded: false });
    expect((await pack()).used_sessions).toBe(5);
    expect(await audits()).toBe(0);
  });

  it('a passed session is final', async () => {
    await checkedIn();
    await ownerQuery(`UPDATE attendances SET attendance_status = 'CONFIRMED_PASS' WHERE member_id = $1`, [
      member.userId,
    ]);
    for (const present of [true, false]) {
      const res = await review({ present });
      expect(res.status).toBe(409);
      expect(res.body.error.code).toBe('ATTENDANCE_ALREADY_PASSED');
    }
    expect((await pack()).used_sessions).toBe(5);
  });

  it('shows up as reviewed on the coach roster', async () => {
    await review({ present: false });
    const res = await ctx.api
      .get(`/api/v1/coach/sessions/${sessionId}/roster?filter=reviewed`)
      .set(bearer(coach));
    expect(res.body.data).toEqual([expect.objectContaining({ memberId: member.userId, status: 'ABSENT' })]);
  });

  it('validates ids and body', async () => {
    for (const body of [{}, { present: 'yes' }, { present: null }, { present: false, note: 7 }]) {
      expect((await review(body)).status).toBe(400);
    }
    expect((await review({ present: false }, coach, 'not-a-uuid')).status).toBe(400);
    expect((await review({ present: false }, coach, sessionId, 'not-a-uuid')).status).toBe(400);
  });

  it.each([
    ['500 characters', 'a'.repeat(500), 'a'.repeat(500)],
    ['trimmed text with accents and emoji', '  Đứng thủ tốt 👊  ', 'Đứng thủ tốt 👊'],
    ['decomposed accents', 'Tiến bộ', 'Tiến bộ'],
    ['quotes and markup', `'"<b>%_\\`, `'"<b>%_\\`],
    ['only spaces', '    ', null],
  ])('stores a note: %s', async (_name, note, stored) => {
    const res = await review({ present: false, note });
    expect(res.status).toBe(200);
    expect(res.body.data.coachNote).toBe(stored);
    expect((await row()).coach_note).toBe(stored);
  });

  it('rejects a note of 501 characters', async () => {
    const res = await review({ present: false, note: 'a'.repeat(501) });
    expect(res.status).toBe(400);
    expect(res.body.error.details[0]).toEqual({ path: 'note', message: 'Ghi chú tối đa 500 ký tự.' });
    expect(await row()).toBeUndefined();
  });

  it('edits the note without notifying again and keeps it when omitted', async () => {
    await review({ present: false, note: 'Báo bận' });
    await review({ present: false });
    expect((await row()).coach_note).toBe('Báo bận');
    await review({ present: false, note: 'Báo ốm' });
    expect((await row()).coach_note).toBe('Báo ốm');
    await review({ present: false, note: '' });
    expect((await row()).coach_note).toBeNull();
    expect(await absentNotices()).toBe(1);
  });
});
