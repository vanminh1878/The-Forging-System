import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { DomainEvents, eventBus } from '../../src/common/events/event-bus';
import { fixedClock, resetClock, setClock } from '../../src/common/utils/clock';
import { addDays } from '../../src/common/utils/time';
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

// Day 0 is Mon 2026-11-02; a session starts 18:00 local (UTC+7) = 11:00Z and the coach confirms that evening.
const DAY0 = '2026-11-02';

interface LedgerRow {
  id: string;
  source: string;
  dp_amount: number;
  is_capped: boolean;
  note: string;
  idempotency_key: string | null;
  attendance_id: string | null;
}

describe('comeback bonus: CMB-01..04', () => {
  let ctx: TestContext;
  let coach: { token: string; userId: string };
  let coach2: { token: string };
  let adminId: string;
  let q1: string;
  let member: { token: string; userId: string };
  const awarded: { memberId: string; source: string; dpDelta: number }[] = [];

  const at = (iso: string) => setClock(fixedClock(new Date(iso)));
  const eveningOf = (day: number) => `${addDays(DAY0, day)}T16:00:00.000Z`;

  async function newMember() {
    const m = await registerMember(ctx.api);
    await ownerQuery(
      `INSERT INTO memberships (tenant_id, member_id, package_type_id, start_date, end_date, total_sessions, used_sessions, status)
       SELECT $1, $2, id, '2026-10-01', '2027-12-31', NULL, 0, 'ACTIVE' FROM package_types WHERE code = 'BOOK_1'`,
      [ctx.tenantId, m.userId],
    );
    return m;
  }

  /** A session `day` days after day 0 that the member has checked into, awaiting the coach. */
  async function ready(day: number, hour = 11, memberId = member.userId, coachId = coach.userId) {
    const start = `${addDays(DAY0, day)}T${String(hour).padStart(2, '0')}:00:00.000Z`;
    const id = (
      await ownerQuery<{ id: string }>(
        `INSERT INTO sessions (tenant_id, branch_id, session_type_code, coach_id, title, starts_at, ends_at)
         VALUES ($1, $2, 'GROUP', $3, 'Boxing tối', $4, $4::timestamptz + interval '1 hour') RETURNING id`,
        [ctx.tenantId, q1, coachId, start],
      )
    )[0].id;
    await ownerQuery(
      `INSERT INTO attendances (tenant_id, session_id, member_id, membership_id, checkin_at, attendance_status)
       SELECT $1, $2, $3, id, $4, 'AWAITING_COACH' FROM memberships WHERE member_id = $3`,
      [ctx.tenantId, id, memberId, start],
    );
    return id;
  }
  const review = (sessionId: string, body: object, token = coach.token, memberId = member.userId) =>
    ctx.api.put(`/api/v1/coach/sessions/${sessionId}/attendances/${memberId}`).set(bearer(token)).send(body);

  /** Confirms a passed session `day` days after day 0, the same evening unless `confirmDay` says later. */
  async function passOn(day: number, confirmDay = day, percent = 80) {
    const id = await ready(day);
    at(eveningOf(confirmDay));
    const res = await review(id, { present: true, completionPercent: percent });
    expect(res.status).toBe(200);
    return id;
  }

  const ledger = (memberId = member.userId, source = 'COMEBACK') =>
    ownerQuery<LedgerRow>(
      `SELECT id, source, dp_amount, is_capped, note, idempotency_key, attendance_id
         FROM point_transactions WHERE member_id = $1 AND source = $2 ORDER BY occurred_at, created_at`,
      [memberId, source],
    );
  const notices = (memberId = member.userId) =>
    ownerQuery<{ event_type: string; title: string; body: string }>(
      `SELECT event_type, title, body FROM notifications
        WHERE user_id = $1 AND event_type = 'COMEBACK_BONUS' ORDER BY created_at`,
      [memberId],
    );
  const balance = async (memberId = member.userId) =>
    (
      await ownerQuery<{ dp_balance: number }>(`SELECT dp_balance FROM members WHERE user_id = $1`, [
        memberId,
      ])
    )[0].dp_balance;
  const sessionDp = async () => (await ledger(member.userId, 'SESSION'))[0].dp_amount;
  const configure = (key: string, value: number) =>
    ctx.tx(() => ctx.services.settings.set(key, value, adminId, 'test'));
  /** Capped-source DP already posted this month (the test month is November 2026). */
  const preload = (dp: number) =>
    ownerQuery(
      `INSERT INTO point_transactions (tenant_id, member_id, source, dp_amount, note, occurred_at)
       VALUES ($1, $2, 'CHALLENGE', $3, 'Đã có sẵn trong tháng', '2026-11-01T01:00:00Z')`,
      [ctx.tenantId, member.userId, dp],
    );

  beforeAll(async () => {
    ctx = await bootTestApp();
    const staff = async (role: 'COACH' | 'ADMIN') => {
      const s = await createStaff({ role, fullName: role, phone: nextPhone() });
      return { userId: s.userId, token: (await login(ctx.api, s.phone)).token };
    };
    coach = await staff('COACH');
    coach2 = await staff('COACH');
    adminId = (await staff('ADMIN')).userId;
    q1 = (await ownerQuery<{ id: string }>(`SELECT id FROM branches WHERE code = 'Q1'`))[0].id;
    eventBus.on<{ memberId: string; source: string; dpDelta: number }>(DomainEvents.POINTS_AWARDED, (e) => {
      awarded.push(e);
    });
  });
  beforeEach(async () => {
    await ownerQuery(`DELETE FROM system_configs`);
    awarded.length = 0;
    member = await newMember();
  });
  afterEach(() => vi.restoreAllMocks());
  afterAll(() => resetClock());

  describe('who earns it', () => {
    it('gives nothing for the first session ever', async () => {
      await passOn(0);
      expect(await ledger()).toEqual([]);
      expect(await notices()).toEqual([]);
    });

    it('needs 14 full days: 13 pays nothing, 14 pays, 15 pays', async () => {
      await passOn(0);
      await passOn(13);
      expect(await ledger()).toEqual([]);

      const fifteen = await newMember();
      member = fifteen;
      await passOn(0);
      await passOn(15);
      const [row] = await ledger();
      expect(row.dp_amount).toBe(50);
      expect(row.note).toBe('Quay lại tập sau 15 ngày vắng');
    });

    it('pays 50 DP after exactly 14 days, with the ledger traced to the returning session and a notice', async () => {
      const first = await passOn(0);
      const back = await passOn(14);
      const rows = await ledger();
      expect(rows).toHaveLength(1);
      const [firstAttendance] = await ownerQuery<{ id: string }>(
        `SELECT id FROM attendances WHERE session_id = $1`,
        [first],
      );
      const [backAttendance] = await ownerQuery<{ id: string }>(
        `SELECT id FROM attendances WHERE session_id = $1`,
        [back],
      );
      expect(rows[0]).toMatchObject({
        source: 'COMEBACK',
        dp_amount: 50,
        is_capped: false,
        note: 'Quay lại tập sau 14 ngày vắng',
        idempotency_key: `${ctx.tenantId}:comeback:${firstAttendance.id}`,
        attendance_id: backAttendance.id,
      });
      expect(await balance()).toBe((await sessionDp()) * 2 + 50);
      expect(await notices()).toEqual([
        {
          event_type: 'COMEBACK_BONUS',
          title: 'WELCOME BACK',
          body: 'WELCOME BACK. Sau 14 ngày vắng, bạn nhận +50 DP.',
        },
      ]);
      // The ledger announces the change, so ranks and anything else listening re-evaluate.
      expect(awarded).toContainEqual(
        expect.objectContaining({ memberId: member.userId, source: 'COMEBACK', dpDelta: 50 }),
      );
    });

    it('measures from the last PASSED session: a fail or an absence in between is not a visit', async () => {
      await passOn(0);
      const failed = await ready(10);
      at(eveningOf(10));
      expect((await review(failed, { present: true, completionPercent: 50 })).status).toBe(200);
      const absent = await ready(12);
      at(eveningOf(12));
      expect((await review(absent, { present: false })).status).toBe(200);
      expect(await ledger()).toEqual([]);

      await passOn(20);
      const rows = await ledger();
      expect(rows).toHaveLength(1);
      expect(rows[0].note).toBe('Quay lại tập sau 20 ngày vắng');
    });

    it('counts calendar days in local time, across midnight', async () => {
      // 23:30 local on day 0 and 00:30 local on day 14: 13 days and one hour of clock time, 14 calendar days.
      const late = await ready(0, 16); // 16:00Z = 23:00 local
      at(`${addDays(DAY0, 0)}T17:00:00.000Z`);
      expect((await review(late, { present: true, completionPercent: 80 })).status).toBe(200);
      const early = await ready(13, 18); // 18:00Z day 13 = 01:00 local day 14
      at(`${addDays(DAY0, 13)}T19:00:00.000Z`);
      expect((await review(early, { present: true, completionPercent: 80 })).status).toBe(200);
      expect((await ledger())[0].note).toBe('Quay lại tập sau 14 ngày vắng');
    });
  });

  describe('once per absence', () => {
    it('does not pay again for the next session, nor when the same confirmation is sent again', async () => {
      await passOn(0);
      const back = await passOn(14);
      const again = await review(back, { present: true, completionPercent: 80 });
      expect(again.status).toBe(200);
      await passOn(15);
      expect(await ledger()).toHaveLength(1);
      expect(await notices()).toHaveLength(1);
    });

    it('pays each absence once: two long breaks, two bonuses', async () => {
      await passOn(0);
      await passOn(14);
      await passOn(30);
      const rows = await ledger();
      expect(rows.map((r) => r.dp_amount)).toEqual([50, 50]);
      expect(new Set(rows.map((r) => r.idempotency_key)).size).toBe(2);
      expect((await notices()).map((n) => n.body)).toEqual([
        'WELCOME BACK. Sau 14 ngày vắng, bạn nhận +50 DP.',
        'WELCOME BACK. Sau 16 ngày vắng, bạn nhận +50 DP.',
      ]);
    });

    it('a second regular pass on the return day is not a session and pays nothing more', async () => {
      await passOn(0);
      await passOn(14);
      const second = await ready(14, 13);
      at('2026-11-16T17:00:00.000Z');
      expect((await review(second, { present: true, completionPercent: 80 })).status).toBe(200);
      expect(await ledger()).toHaveLength(1);
    });

    it('a session confirmed late pays nothing extra for an absence that was already paid', async () => {
      await passOn(0);
      const middle = await ready(16);
      await passOn(20); // return, confirmed first: 20 days
      expect(await ledger()).toHaveLength(1);
      at(eveningOf(25));
      expect((await review(middle, { present: true, completionPercent: 80 })).status).toBe(200);
      expect(await ledger()).toHaveLength(1);
    });

    it('works for a batch confirmation too, and a repeated batch pays once', async () => {
      await passOn(0);
      const id = await ready(14);
      at(eveningOf(14));
      const bulk = () =>
        ctx.api
          .post(`/api/v1/coach/sessions/${id}/attendances/bulk`)
          .set(bearer(coach.token))
          .send({ memberIds: [member.userId], present: true, completionPercent: 80 });
      expect((await bulk()).status).toBe(200);
      expect((await bulk()).status).toBe(200);
      expect(await ledger()).toHaveLength(1);
    });
  });

  describe('settings', () => {
    it('follows the configured gap and amount', async () => {
      await configure('points.comeback_gap_days', 7);
      await configure('points.comeback_dp', 80);
      await passOn(0);
      await passOn(6);
      expect(await ledger()).toEqual([]);
      await passOn(13);
      const [row] = await ledger();
      expect(row.dp_amount).toBe(80);
      expect(row.note).toBe('Quay lại tập sau 7 ngày vắng');
    });

    it('writes nothing and sends nothing when the bonus is set to 0', async () => {
      await configure('points.comeback_dp', 0);
      await passOn(0);
      await passOn(30);
      expect(await ledger()).toEqual([]);
      expect(await notices()).toEqual([]);
    });
  });

  describe('monthly cap', () => {
    it('trims the bonus to the room left and announces what was really given', async () => {
      await passOn(0);
      const s = await sessionDp();
      await preload(1200 - 2 * s - 20); // after the return session only 20 DP of the month are left
      await passOn(14);
      const [row] = await ledger();
      expect(row).toMatchObject({ dp_amount: 20, is_capped: true });
      expect(row.note).toContain('CAPPED');
      expect((await notices())[0].body).toBe('WELCOME BACK. Sau 14 ngày vắng, bạn nhận +20 DP.');
    });

    it('spends the absence without a notice when the cap is already full', async () => {
      await passOn(0);
      const s = await sessionDp();
      await preload(1200 - 2 * s);
      await passOn(14);
      const rows = await ledger();
      expect(rows).toHaveLength(1);
      expect(rows[0]).toMatchObject({ dp_amount: 0, is_capped: true });
      expect(await notices()).toEqual([]);
      await passOn(15);
      expect(await ledger()).toHaveLength(1);
    });
  });

  describe('transaction', () => {
    it('rolls the confirmation back with the bonus when the notice cannot be written', async () => {
      await passOn(0);
      const id = await ready(14);
      at(eveningOf(14));
      const notifications = ctx.services.notifications;
      const original = notifications.notifyFromTemplate.bind(notifications);
      // Only the comeback notice fails: the session notice written just before it must roll back too.
      const spy = vi
        .spyOn(notifications, 'notifyFromTemplate')
        .mockImplementation(async (userId, event, vars, opts) => {
          if (event === 'COMEBACK_BONUS') throw new Error('boom');
          return original(userId, event, vars, opts);
        });
      const res = await review(id, { present: true, completionPercent: 80 });
      expect(res.status).toBeGreaterThanOrEqual(500);
      expect(await ledger()).toEqual([]);
      const [row] = await ownerQuery<{ attendance_status: string }>(
        `SELECT attendance_status FROM attendances WHERE session_id = $1`,
        [id],
      );
      expect(row.attendance_status).toBe('AWAITING_COACH');
      expect(await ledger(member.userId, 'SESSION')).toHaveLength(1);
      spy.mockRestore();
      // The coach confirms again and the learner gets the bonus.
      expect((await review(id, { present: true, completionPercent: 80 })).status).toBe(200);
      expect(await ledger()).toHaveLength(1);
    });
  });

  describe('access', () => {
    it('is only reachable through the coach confirmation: 401 without a token, 403 for a learner, 404 for another coach', async () => {
      await passOn(0);
      const id = await ready(14);
      at(eveningOf(14));
      const body = { present: true, completionPercent: 80 };
      const url = `/api/v1/coach/sessions/${id}/attendances/${member.userId}`;
      expect((await ctx.api.put(url).send(body)).status).toBe(401);
      expect((await review(id, body, member.token)).status).toBe(403);
      expect((await review(id, body, coach2.token)).status).toBe(404);
      expect(await ledger()).toEqual([]);
      expect((await review(id, body)).status).toBe(200);
      expect(await ledger()).toHaveLength(1);
    });

    it('shows the bonus in the learner own ledger and no one else', async () => {
      await passOn(0);
      await passOn(14);
      const own = await ctx.api
        .get('/api/v1/me/points/transactions?source=COMEBACK')
        .set(bearer(member.token));
      expect(own.status).toBe(200);
      expect(own.body.data).toHaveLength(1);
      expect(own.body.data[0]).toMatchObject({ source: 'COMEBACK', dpAmount: 50 });

      const other = await newMember();
      expect(
        (await ctx.api.get('/api/v1/me/points/transactions?source=COMEBACK').set(bearer(other.token))).body
          .data,
      ).toEqual([]);
      expect(
        (await ctx.api.get(`/api/v1/members/${member.userId}/points/transactions`).set(bearer(other.token)))
          .status,
      ).toBe(403);
      expect((await ctx.api.get('/api/v1/me/points/transactions')).status).toBe(401);
    });
  });
});
