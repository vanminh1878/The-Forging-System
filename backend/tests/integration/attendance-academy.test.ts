import { randomUUID } from 'node:crypto';
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { DomainEvents, eventBus } from '../../src/common/events/event-bus';
import { fixedClock, resetClock, setClock } from '../../src/common/utils/clock';
import type { AcademyResultRecordedEvent } from '../../src/shared/events';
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
  type?: 'GROUP' | 'ACADEMY' | 'WORKSHOP';
  isExam?: boolean;
  status?: string;
}

describe('attendance: ATD-03 Academy / exam result', () => {
  let ctx: TestContext;
  let coach: { token: string; userId: string };
  let coach2: { token: string; userId: string };
  let reception: { token: string };
  let admin: { token: string; userId: string };
  let q1: string;
  let packageTypeId: string;
  let member: { token: string; userId: string };
  const events: AcademyResultRecordedEvent[] = [];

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
        `INSERT INTO sessions (tenant_id, branch_id, session_type_code, coach_id, title, starts_at, ends_at, is_exam, status)
         VALUES ($1, $2, $3, $4, 'Kiểm tra Academy', $5, $5::timestamptz + interval '1 hour', $6, $7) RETURNING id`,
        [
          ctx.tenantId,
          q1,
          s.type ?? 'ACADEMY',
          s.coachId ?? coach.userId,
          s.start ?? START,
          s.isExam ?? false,
          s.status ?? 'SCHEDULED',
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

  const ready = async (seed: SessionSeed = {}, memberId = member.userId) => {
    const id = await session(seed);
    await checkIn(id, memberId, seed.start ?? START);
    return id;
  };

  const review = (sessionId: string, body: object, memberId = member.userId, token = coach.token) =>
    ctx.api.put(`/api/v1/coach/sessions/${sessionId}/attendances/${memberId}`).set(bearer(token)).send(body);
  const confirm = (sessionId: string, extra: object = {}, memberId = member.userId) =>
    review(sessionId, { present: true, completionPercent: 80, ...extra }, memberId);
  /** A session in which the learner was confirmed as passed: ready for the Academy result. */
  const confirmed = async (seed: SessionSeed = {}, memberId = member.userId, extra: object = {}) => {
    const id = await ready(seed, memberId);
    expect((await confirm(id, extra, memberId)).body.data.status).toBe('CONFIRMED_PASS');
    return id;
  };

  const result = (sessionId: string, body: object, memberId = member.userId, token = coach.token) =>
    ctx.api
      .put(`/api/v1/coach/sessions/${sessionId}/attendances/${memberId}/academy-result`)
      .set(bearer(token))
      .send(body);
  const bulk = (sessionId: string, body: object, token = coach.token) =>
    ctx.api.post(`/api/v1/coach/sessions/${sessionId}/academy-results/bulk`).set(bearer(token)).send(body);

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
        WHERE member_id = $1 ORDER BY source, created_at`,
      [memberId],
    );
  const balance = async (memberId = member.userId) =>
    (
      await ownerQuery<{ dp_balance: number; marks_balance: number }>(
        `SELECT dp_balance, marks_balance FROM members WHERE user_id = $1`,
        [memberId],
      )
    )[0];
  const row = async (sessionId: string, memberId = member.userId) =>
    (
      await ownerQuery<{
        id: string;
        attendance_status: string;
        academy_result: string | null;
        academy_note: string | null;
        dp_awarded: number;
        marks_awarded: number;
      }>(
        `SELECT id, attendance_status, academy_result, academy_note, dp_awarded, marks_awarded
           FROM attendances WHERE session_id = $1 AND member_id = $2`,
        [sessionId, memberId],
      )
    )[0];
  const notices = (memberId = member.userId) =>
    ownerQuery<{ event_type: string; title: string; body: string }>(
      `SELECT event_type, title, body FROM notifications
        WHERE user_id = $1 AND event_type IN ('SESSION_COMPLETED', 'ACADEMY_FAILED') ORDER BY created_at`,
      [memberId],
    );
  const audits = (attendanceId: string) =>
    ownerQuery<{ actor_id: string; before_data: unknown; after_data: unknown; reason: string }>(
      `SELECT actor_id, before_data, after_data, reason FROM audit_logs
        WHERE action = 'ACADEMY_RESULT_RECORDED' AND entity_id::text = $1 ORDER BY created_at`,
      [attendanceId],
    );
  const configure = (key: string, value: number) =>
    ctx.tx(() => ctx.services.settings.set(key, value, admin.userId, 'test'));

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
    eventBus.on<AcademyResultRecordedEvent>(DomainEvents.ACADEMY_RESULT_RECORDED, (e) => {
      events.push(e);
    });
  });
  beforeEach(async () => {
    at(DURING);
    events.length = 0;
    await ownerQuery(`DELETE FROM system_configs`);
    await ownerQuery(`UPDATE attendances SET attitude_granted = false`);
    member = await newMember();
  });
  afterAll(() => resetClock());

  describe('PASS', () => {
    it('posts the Academy points once: ledger, totals, notice, audit and event', async () => {
      const id = await confirmed();
      // The confirmation itself earns nothing on an Academy session.
      expect(await ledger()).toEqual([]);
      const res = await result(id, { passed: true, note: 'Đòn chân tốt' });
      expect(res.status).toBe(200);
      const saved = await row(id);
      expect(res.body.data).toMatchObject({
        attendanceId: saved.id,
        sessionId: id,
        memberId: member.userId,
        academyResult: 'PASS',
        academyNote: 'Đòn chân tốt',
        dpAwarded: 70,
        marksAwarded: 25,
        academyDp: 70,
        academyMarks: 25,
        warnings: [],
      });
      expect(saved).toMatchObject({
        academy_result: 'PASS',
        academy_note: 'Đòn chân tốt',
        dp_awarded: 70,
        marks_awarded: 25,
      });
      expect(await ledger()).toEqual([
        {
          source: 'ACADEMY',
          dp_amount: 70,
          marks_amount: 25,
          idempotency_key: `${ctx.tenantId}:academy:${saved.id}`,
          created_by: coach.userId,
          is_capped: false,
        },
      ]);
      expect(await balance()).toMatchObject({ dp_balance: 70, marks_balance: 25 });
      expect(await notices()).toEqual([
        { event_type: 'SESSION_COMPLETED', title: 'WORK DONE', body: expect.stringContaining('70 DP') },
      ]);
      const trail = await audits(saved.id);
      expect(trail).toHaveLength(1);
      expect(trail[0]).toMatchObject({
        actor_id: coach.userId,
        before_data: { academyResult: null, academyNote: null },
        after_data: { academyResult: 'PASS', academyNote: 'Đòn chân tốt', dp: 70, marks: 25 },
        reason: 'Đòn chân tốt',
      });
      expect(events).toEqual([
        {
          attendanceId: saved.id,
          memberId: member.userId,
          sessionId: id,
          branchId: q1,
          passed: true,
          recordedBy: coach.userId,
        },
      ]);
    });

    it('works for an exam session of any type', async () => {
      const id = await confirmed({ type: 'GROUP', isExam: true });
      expect((await result(id, { passed: true })).body.data).toMatchObject({
        dpAwarded: 70,
        marksAwarded: 25,
      });
    });

    it('adds up with the attitude points of the same session', async () => {
      const id = await confirmed({}, member.userId, { attitude: true, attitudeReason: 'Hỗ trợ bạn tập' });
      expect((await row(id)).dp_awarded).toBe(5);
      const res = await result(id, { passed: true });
      expect(res.body.data).toMatchObject({
        dpAwarded: 75,
        marksAwarded: 30,
        academyDp: 70,
        academyMarks: 25,
      });
      expect((await ledger()).map((t) => [t.source, t.dp_amount, t.marks_amount])).toEqual([
        ['ACADEMY', 70, 25],
        ['ATTITUDE', 5, 5],
      ]);
    });

    it('follows the configured Academy points', async () => {
      await configure('points.academy_pass_dp', 40);
      await configure('points.academy_pass_marks', 0);
      const id = await confirmed();
      expect((await result(id, { passed: true })).body.data).toMatchObject({
        academyDp: 40,
        academyMarks: 0,
      });
      expect(await ledger()).toMatchObject([{ source: 'ACADEMY', dp_amount: 40, marks_amount: 0 }]);
    });

    it('writes no ledger row when both amounts are configured as zero', async () => {
      await configure('points.academy_pass_dp', 0);
      await configure('points.academy_pass_marks', 0);
      const id = await confirmed();
      const res = await result(id, { passed: true });
      expect(res.body.data).toMatchObject({ academyResult: 'PASS', academyDp: 0, dpAwarded: 0 });
      expect(await ledger()).toEqual([]);
      expect(await notices()).toEqual([]);
    });

    it('respects the monthly DP cap and still records the pass', async () => {
      await configure('points.dp_monthly_cap', 30);
      const id = await confirmed();
      expect((await result(id, { passed: true })).body.data).toMatchObject({
        academyDp: 30,
        academyMarks: 25,
      });
      expect((await ledger())[0]).toMatchObject({ source: 'ACADEMY', dp_amount: 30, is_capped: true });
    });

    it('records the pass without points when the daily limit did not count the session', async () => {
      at('2026-11-02T16:00:00.000Z');
      const regular = await ready({ type: 'GROUP', start: '2026-11-02T13:00:00.000Z' });
      const academy = await ready({ start: '2026-11-02T14:00:00.000Z' });
      expect((await confirm(regular)).body.data.status).toBe('CONFIRMED_PASS');
      expect((await confirm(academy)).body.data.warnings.map((w: { code: string }) => w.code)).toEqual([
        'DAILY_LIMIT_REACHED',
      ]);
      const res = await result(academy, { passed: true });
      expect(res.status).toBe(200);
      expect(res.body.data).toMatchObject({
        academyResult: 'PASS',
        academyDp: 0,
        dpAwarded: 0,
        warnings: [{ code: 'DAILY_LIMIT_REACHED' }],
      });
      expect((await ledger()).map((t) => t.source)).toEqual(['SESSION']);
    });

    it('sending the same pass again changes nothing: no second ledger row, notice, audit or event', async () => {
      const id = await confirmed();
      await result(id, { passed: true, note: 'Tốt' });
      const again = await result(id, { passed: true, note: 'Tốt' });
      expect(again.status).toBe(200);
      expect(again.body.data).toMatchObject({
        academyResult: 'PASS',
        dpAwarded: 70,
        academyDp: 0,
        academyMarks: 0,
      });
      const withoutNote = await result(id, { passed: true });
      expect(withoutNote.body.data.academyNote).toBe('Tốt');
      expect(await ledger()).toHaveLength(1);
      expect(await notices()).toHaveLength(1);
      expect(await audits((await row(id)).id)).toHaveLength(1);
      expect(events).toHaveLength(1);
      expect(await balance()).toMatchObject({ dp_balance: 70, marks_balance: 25 });
    });

    it('a repeated pass may still change or clear the note, without new points', async () => {
      const id = await confirmed();
      await result(id, { passed: true, note: 'Tốt' });
      expect((await result(id, { passed: true, note: 'Rất tốt' })).body.data).toMatchObject({
        academyNote: 'Rất tốt',
        academyDp: 0,
      });
      expect((await result(id, { passed: true, note: '   ' })).body.data.academyNote).toBeNull();
      expect((await row(id)).academy_note).toBeNull();
      expect(await ledger()).toHaveLength(1);
      expect(await audits((await row(id)).id)).toHaveLength(3);
      expect(events).toHaveLength(1);
    });

    it('two requests at once post the points one time', async () => {
      const id = await confirmed();
      const results = await Promise.all([result(id, { passed: true }), result(id, { passed: true })]);
      expect(results.map((r) => r.status)).toEqual([200, 200]);
      expect(results.map((r) => r.body.data.academyDp).sort()).toEqual([0, 70]);
      expect(await ledger()).toHaveLength(1);
      expect(await balance()).toMatchObject({ dp_balance: 70, marks_balance: 25 });
    });

    it('a pass is final: it cannot become a fail', async () => {
      const id = await confirmed();
      await result(id, { passed: true });
      const res = await result(id, { passed: false });
      expect(res.status).toBe(409);
      expect(res.body.error.code).toBe('ACADEMY_RESULT_FINAL');
      expect(await row(id)).toMatchObject({ academy_result: 'PASS', dp_awarded: 70 });
      expect(await ledger()).toHaveLength(1);
    });
  });

  describe('FAIL', () => {
    it('posts nothing, tells the learner and keeps the note', async () => {
      const id = await confirmed();
      const res = await result(id, { passed: false, note: 'Cần ôn đòn tay' });
      expect(res.status).toBe(200);
      expect(res.body.data).toMatchObject({
        academyResult: 'FAIL',
        academyNote: 'Cần ôn đòn tay',
        dpAwarded: 0,
        academyDp: 0,
      });
      expect(await ledger()).toEqual([]);
      expect(await notices()).toEqual([
        {
          event_type: 'ACADEMY_FAILED',
          title: 'CHƯA ĐẠT KIỂM TRA',
          body: expect.stringContaining('Kiểm tra Academy'),
        },
      ]);
      expect(await audits((await row(id)).id)).toMatchObject([
        { after_data: { academyResult: 'FAIL' }, reason: 'Cần ôn đòn tay' },
      ]);
      expect(events).toMatchObject([{ passed: false }]);
    });

    it('sending the same fail again announces nothing new', async () => {
      const id = await confirmed();
      await result(id, { passed: false });
      expect((await result(id, { passed: false })).status).toBe(200);
      expect(await notices()).toHaveLength(1);
      expect(events).toHaveLength(1);
      expect(await audits((await row(id)).id)).toHaveLength(1);
    });

    it('can be corrected to a pass, which then posts the points once', async () => {
      const id = await confirmed();
      await result(id, { passed: false, note: 'Chưa đạt' });
      const retake = await result(id, { passed: true });
      expect(retake.status).toBe(200);
      // The note stays when none is sent.
      expect(retake.body.data).toMatchObject({
        academyResult: 'PASS',
        academyNote: 'Chưa đạt',
        academyDp: 70,
      });
      await result(id, { passed: true });
      expect(await ledger()).toHaveLength(1);
      expect((await notices()).map((n) => n.event_type)).toEqual(['ACADEMY_FAILED', 'SESSION_COMPLETED']);
      expect(events.map((e) => e.passed)).toEqual([false, true]);
    });
  });

  describe('who and when', () => {
    it('refuses a regular session', async () => {
      const id = await confirmed({ type: 'GROUP' });
      const res = await result(id, { passed: true });
      expect(res.status).toBe(422);
      expect(res.body.error.code).toBe('SESSION_NOT_ACADEMY');
    });

    it('refuses a learner who was not confirmed as passed', async () => {
      const absentMember = (await newMember()).userId;
      const belowMember = (await newMember()).userId;
      const awaiting = await ready();
      const absent = await ready({}, absentMember);
      const below = await ready({}, belowMember);
      await review(absent, { present: false }, absentMember);
      await review(below, { present: true, completionPercent: 50 }, belowMember);
      const cases: [string, string][] = [
        [awaiting, member.userId],
        [absent, absentMember],
        [below, belowMember],
      ];
      for (const [sessionId, memberId] of cases) {
        const res = await result(sessionId, { passed: true }, memberId);
        expect(res.status).toBe(422);
        expect(res.body.error.code).toBe('ACADEMY_NOT_CONFIRMED');
        expect((await row(sessionId, memberId)).academy_result).toBeNull();
      }
      expect(await ledger(member.userId)).toEqual([]);
    });

    it('refuses a learner who is not in the session', async () => {
      const id = await confirmed();
      const stranger = await newMember();
      const res = await result(id, { passed: true }, stranger.userId);
      expect(res.status).toBe(404);
      expect(res.body.error.code).toBe('MEMBER_NOT_IN_SESSION');
    });

    it("hides another coach's session", async () => {
      const id = await confirmed();
      const res = await result(id, { passed: true }, member.userId, coach2.token);
      expect(res.status).toBe(404);
      expect(
        (await bulk(id, { results: [{ memberId: member.userId, passed: true }] }, coach2.token)).status,
      ).toBe(404);
      expect((await row(id)).academy_result).toBeNull();
    });

    it('waits for the start of the session', async () => {
      const id = await ready({ start: '2026-11-03T11:00:00.000Z' });
      const res = await result(id, { passed: true });
      expect(res.status).toBe(422);
      expect(res.body.error.code).toBe('SESSION_NOT_STARTED');
    });

    it('takes a result from the second the session starts', async () => {
      const id = await confirmed();
      at('2026-11-02T10:59:59.000Z');
      expect((await result(id, { passed: true })).body.error.code).toBe('SESSION_NOT_STARTED');
      at(START);
      expect((await result(id, { passed: true })).status).toBe(200);
    });

    it('refuses a cancelled session', async () => {
      const id = await confirmed();
      await ownerQuery(`UPDATE sessions SET status = 'CANCELLED' WHERE id = $1`, [id]);
      const res = await result(id, { passed: true });
      expect(res.status).toBe(422);
      expect(res.body.error.code).toBe('SESSION_CANCELLED');
    });
  });

  describe('permissions', () => {
    it('401 without a token, 403 for every role but the coach', async () => {
      const id = await confirmed();
      const path = `/api/v1/coach/sessions/${id}/attendances/${member.userId}/academy-result`;
      const bulkPath = `/api/v1/coach/sessions/${id}/academy-results/bulk`;
      const body = { passed: true };
      const batch = { results: [{ memberId: member.userId, passed: true }] };
      expect((await ctx.api.put(path).send(body)).status).toBe(401);
      expect((await ctx.api.post(bulkPath).send(batch)).status).toBe(401);
      for (const token of [member.token, reception.token, admin.token]) {
        expect((await ctx.api.put(path).set(bearer(token)).send(body)).status).toBe(403);
        expect((await ctx.api.post(bulkPath).set(bearer(token)).send(batch)).status).toBe(403);
      }
      expect((await row(id)).academy_result).toBeNull();
      expect(await ledger()).toEqual([]);
    });
  });

  describe('validation', () => {
    it.each([
      ['missing', {}],
      ['a string', { passed: 'true' }],
      ['null', { passed: null }],
      ['a number', { passed: 1 }],
      ['a note that is not text', { passed: true, note: 5 }],
      ['a note of 501 characters', { passed: true, note: 'a'.repeat(501) }],
    ])('rejects passed %s', async (_label, body) => {
      const id = await confirmed();
      const res = await result(id, body);
      expect(res.status).toBe(400);
      expect(res.body.error.code).toBe('VALIDATION_ERROR');
      expect((await row(id)).academy_result).toBeNull();
    });

    it('rejects ids that are not UUIDs', async () => {
      const id = await confirmed();
      expect((await result('khong-phai-uuid', { passed: true })).status).toBe(400);
      expect((await result(id, { passed: true }, 'khong-phai-uuid')).status).toBe(400);
    });

    it('accepts a note of 499, 500 and 500 + spaces; stores it trimmed', async () => {
      for (const note of ['a'.repeat(499), 'a'.repeat(500), `${'a'.repeat(500)}   `]) {
        const id = await confirmed({}, (await newMember()).userId);
        const [{ member_id: memberId }] = await ownerQuery<{ member_id: string }>(
          `SELECT member_id FROM attendances WHERE session_id = $1`,
          [id],
        );
        const res = await result(id, { passed: false, note }, memberId);
        expect(res.status).toBe(200);
        expect(res.body.data.academyNote).toBe(note.trim());
      }
    });

    it('keeps special characters, emoji and Vietnamese text (NFC and NFD) as sent', async () => {
      const notes = [
        '<b>"Đạt" & \'tốt\'</b> 🥊',
        'Ðạt tốt'.normalize('NFD'),
        'Đạt tốt'.normalize('NFC'),
        'ＡＢＣ１２３',
      ];
      for (const note of notes) {
        const m = await newMember();
        const id = await confirmed({}, m.userId);
        const res = await result(id, { passed: false, note }, m.userId);
        expect(res.status).toBe(200);
        expect(res.body.data.academyNote).toBe(note);
        expect((await row(id, m.userId)).academy_note).toBe(note);
      }
    });

    it('an empty note clears the stored one; no note keeps it', async () => {
      const id = await confirmed();
      await result(id, { passed: false, note: 'Ghi chú' });
      expect((await result(id, { passed: false })).body.data.academyNote).toBe('Ghi chú');
      expect((await result(id, { passed: false, note: '' })).body.data.academyNote).toBeNull();
    });
  });

  describe('roster', () => {
    it('shows the result next to the learner', async () => {
      const id = await confirmed();
      const read = async () =>
        (await ctx.api.get(`/api/v1/coach/sessions/${id}/roster`).set(bearer(coach.token))).body.data[0];
      expect(await read()).toMatchObject({
        memberId: member.userId,
        academyResult: null,
        status: 'CONFIRMED_PASS',
      });
      await result(id, { passed: true });
      expect(await read()).toMatchObject({ academyResult: 'PASS', dpAwarded: 70 });
    });
  });

  describe('bulk (ATD-08)', () => {
    async function learner() {
      const m = await newMember();
      return m.userId;
    }

    it('records a result per learner and reports who was skipped', async () => {
      const id = await session({ isExam: true, type: 'GROUP' });
      const [a, b, c, d] = [await learner(), await learner(), await learner(), await learner()];
      for (const m of [a, b, c]) await checkIn(id, m);
      await checkIn(id, d);
      for (const m of [a, b]) await confirm(id, {}, m);
      await review(id, { present: false }, d);
      const stranger = await learner();

      const res = await bulk(id, {
        results: [
          { memberId: b, passed: false, note: 'Chưa đạt' },
          { memberId: a, passed: true },
          { memberId: c, passed: true },
          { memberId: d, passed: true },
          { memberId: stranger, passed: true },
        ],
      });
      expect(res.status).toBe(200);
      expect(res.body.data.summary).toEqual({ total: 5, recorded: 2, skipped: 3 });
      expect(
        res.body.data.results.map((r: { memberId: string; outcome: string; error?: { code: string } }) => [
          r.memberId,
          r.outcome,
          r.error?.code,
        ]),
      ).toEqual([
        [b, 'RECORDED', undefined],
        [a, 'RECORDED', undefined],
        [c, 'SKIPPED', 'ACADEMY_NOT_CONFIRMED'],
        [d, 'SKIPPED', 'ACADEMY_NOT_CONFIRMED'],
        [stranger, 'SKIPPED', 'MEMBER_NOT_IN_SESSION'],
      ]);
      expect(res.body.data.results[0].result).toMatchObject({
        academyResult: 'FAIL',
        academyNote: 'Chưa đạt',
      });
      expect(res.body.data.results[1].result).toMatchObject({ academyResult: 'PASS', academyDp: 70 });
      expect((await ledger(a)).map((t) => t.source)).toEqual(['ACADEMY']);
      expect(await ledger(b)).toEqual([]);
      expect(await ledger(c)).toEqual([]);
      expect((await notices(b)).map((n) => n.event_type)).toEqual(['ACADEMY_FAILED']);
      expect((await row(id, c)).academy_result).toBeNull();
    });

    it('sending the same batch again posts nothing more', async () => {
      const id = await session();
      const [a, b] = [await learner(), await learner()];
      for (const m of [a, b]) {
        await checkIn(id, m);
        await confirm(id, {}, m);
      }
      const batch = {
        results: [
          { memberId: a, passed: true },
          { memberId: b, passed: false },
        ],
      };
      await bulk(id, batch);
      const again = await bulk(id, batch);
      expect(again.status).toBe(200);
      expect(again.body.data.summary).toEqual({ total: 2, recorded: 2, skipped: 0 });
      expect(again.body.data.results[0].result).toMatchObject({ academyDp: 0, dpAwarded: 70 });
      expect(await ledger(a)).toHaveLength(1);
      expect(await notices(b)).toHaveLength(1);
      expect(events).toHaveLength(2);
    });

    it('skips a learner whose pass is final but goes on with the others', async () => {
      const id = await session();
      const [a, b] = [await learner(), await learner()];
      for (const m of [a, b]) {
        await checkIn(id, m);
        await confirm(id, {}, m);
      }
      await result(id, { passed: true }, a);
      const res = await bulk(id, {
        results: [
          { memberId: a, passed: false },
          { memberId: b, passed: true },
        ],
      });
      expect(res.body.data.results[0]).toMatchObject({
        outcome: 'SKIPPED',
        error: { code: 'ACADEMY_RESULT_FINAL' },
      });
      expect(res.body.data.results[1].outcome).toBe('RECORDED');
      expect((await row(id, a)).academy_result).toBe('PASS');
    });

    it('refuses the whole batch for a regular session, a cancelled one or one not started', async () => {
      const regular = await confirmed({ type: 'GROUP' });
      const one = { results: [{ memberId: member.userId, passed: true }] };
      expect((await bulk(regular, one)).body.error.code).toBe('SESSION_NOT_ACADEMY');
      const future = await ready({ start: '2026-11-03T11:00:00.000Z' });
      expect((await bulk(future, one)).body.error.code).toBe('SESSION_NOT_STARTED');
      const cancelled = await confirmed();
      await ownerQuery(`UPDATE sessions SET status = 'CANCELLED' WHERE id = $1`, [cancelled]);
      expect((await bulk(cancelled, one)).body.error.code).toBe('SESSION_CANCELLED');
    });

    it('validates the list: 1 to 100 learners, no duplicates, valid verdicts', async () => {
      const id = await confirmed();
      const item = (memberId: string = randomUUID()) => ({ memberId, passed: true });
      const bad: [string, object][] = [
        ['no body', {}],
        ['not a list', { results: 'x' }],
        ['empty', { results: [] }],
        ['101 learners', { results: Array.from({ length: 101 }, () => item()) }],
        ['duplicates', { results: [item(member.userId), item(member.userId)] }],
        ['an id that is not a UUID', { results: [{ memberId: 'x', passed: true }] }],
        ['a verdict that is not boolean', { results: [{ memberId: member.userId, passed: 'yes' }] }],
        ['a verdict that is missing', { results: [{ memberId: member.userId }] }],
        ['a note of 501 characters', { results: [{ ...item(member.userId), note: 'a'.repeat(501) }] }],
      ];
      for (const [label, body] of bad) {
        const res = await bulk(id, body);
        expect(res.status, label).toBe(400);
        expect(res.body.error.code, label).toBe('VALIDATION_ERROR');
      }
      expect((await row(id)).academy_result).toBeNull();
    });

    it('takes exactly 100 learners', async () => {
      const id = await confirmed();
      const results = [
        { memberId: member.userId, passed: true },
        ...Array.from({ length: 99 }, () => ({ memberId: randomUUID(), passed: true })),
      ];
      const res = await bulk(id, { results });
      expect(res.status).toBe(200);
      expect(res.body.data.summary).toEqual({ total: 100, recorded: 1, skipped: 99 });
    });
  });
});
