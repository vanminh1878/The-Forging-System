import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest';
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
import { fixedClock, resetClock, setClock } from '../../src/common/utils/clock';
import { runJob } from '../../src/jobs/job.runner';
import { jobs } from '../../src/jobs/registry';

const YEAR = 2051; // the clock is pinned around it, so no other file's season can collide
const JOB = 'leaderboard-close';

describe('leaderboard season closing job (LB-05)', () => {
  let ctx: TestContext;
  let admin: string;
  let adminId: string;
  const members: string[] = [];
  let seasonId: string;

  const run = (key = JOB) => ctx.api.post(`/api/v1/admin/batch-jobs/${key}/run`).set(bearer(admin));
  const at = (iso: string) => setClock(fixedClock(new Date(iso)));
  const dp = (member: string, amount: number, occurredAt: string) =>
    ownerQuery(
      `INSERT INTO point_transactions (tenant_id, member_id, source, dp_amount, note, occurred_at)
       VALUES ($1, $2, 'SESSION', $3, 'lb-05 fixture', $4)`,
      [ctx.tenantId, member, amount, occurredAt],
    );
  const season = async (year: number) =>
    (
      await ownerQuery<{
        id: string;
        status: string;
        closed_at: Date | null;
        closed_by: string | null;
        prize_top1: string | null;
      }>(
        `SELECT id, status, closed_at, closed_by, prize_top1 FROM leaderboard_seasons WHERE season_year = $1`,
        [year],
      )
    )[0];
  const winners = () =>
    ownerQuery<{ member_id: string; rank_position: number; dp_total: number; prize: string | null }>(
      `SELECT member_id, rank_position, dp_total, prize FROM leaderboard_season_winners
        WHERE season_id = $1 ORDER BY rank_position, dp_total DESC, member_id`,
      [seasonId],
    );
  const closeAudits = () =>
    ownerQuery<{ actor_id: string | null; entity_id: string }>(
      `SELECT actor_id, entity_id FROM audit_logs WHERE action = 'LEADERBOARD_SEASON_CLOSED' ORDER BY id`,
    );

  const inbox = () =>
    ownerQuery<{ user_id: string; title: string; body: string; payload: { seasonYear: number } }>(
      `SELECT user_id, title, body, payload FROM notifications
        WHERE event_type = 'LEADERBOARD_TOP' ORDER BY created_at, id`,
    );
  const staffInbox = () =>
    ownerQuery<{ to_role: string; title: string; body: string }>(
      `SELECT to_role, title, body FROM staff_notifications WHERE event_type = 'LEADERBOARD_CLOSED' ORDER BY id`,
    );

  beforeAll(async () => {
    ctx = await bootTestApp();
    const a = await createStaff({ role: 'ADMIN', fullName: 'LB Admin', phone: nextPhone() });
    adminId = a.userId;
    admin = (await login(ctx.api, a.phone)).token;
    await ownerQuery(`DELETE FROM staff_notifications WHERE event_type = 'LEADERBOARD_CLOSED'`);
    await ownerQuery(
      `INSERT INTO leaderboard_seasons (tenant_id, season_year, starts_at, ends_at, prize_top1, prize_top2, prize_top3, prize_top10)
       VALUES ($1, $2::int, make_timestamptz($2::int, 1, 1, 0, 0, 0, 'Asia/Ho_Chi_Minh'),
               make_timestamptz($2::int + 1, 1, 1, 0, 0, 0, 'Asia/Ho_Chi_Minh'), 'Nhất', 'Nhì', 'Ba', 'Top mười')`,
      [ctx.tenantId, YEAR],
    );
    seasonId = (await season(YEAR)).id;
    // Two tied for 1st, one 3rd, six on places 4-9, three tied for 10th, one outside.
    const totals = [1000, 1000, 900, 800, 700, 600, 500, 400, 300, 200, 200, 200, 100];
    for (const [i, total] of totals.entries()) {
      const m = await registerMember(ctx.api, { fullName: `LB ${String(i).padStart(2, '0')}` });
      members.push(m.userId);
      await dp(m.userId, total, `${YEAR}-05-01T05:00:00Z`);
    }
    // The 3rd place belongs to a member whose account is frozen at closing time.
    await ownerQuery(`UPDATE members SET status = 'FROZEN', status_since = now() WHERE user_id = $1`, [
      members[2],
    ]);
    // Local boundaries: the last second of the year counts, midnight does not.
    await dp(members[8], 50, `${YEAR}-12-31T23:59:59+07:00`);
    await dp(members[12], 5000, `${YEAR + 1}-01-01T00:00:00+07:00`);
  });
  afterAll(async () => {
    resetClock();
    await ownerQuery(`DELETE FROM leaderboard_season_winners`);
    await ownerQuery(`DELETE FROM leaderboard_seasons WHERE season_year >= $1`, [YEAR]);
  });

  it('does nothing while the season is still running', async () => {
    at(`${YEAR}-12-31T23:59:59+07:00`);
    const res = await run();
    expect(res.body.data).toMatchObject({ status: 'SUCCESS', resultLines: ['Không có mùa giải cần chốt.'] });
    expect((await season(YEAR)).status).toBe('ACTIVE');
    expect(await winners()).toHaveLength(0);
  });

  it('rolls everything back when closing fails half way', async () => {
    at(`${YEAR + 1}-01-01T00:20:00+07:00`);
    const original = ctx.services.audit.record.bind(ctx.services.audit);
    const spy = vi.spyOn(ctx.services.audit, 'record').mockImplementation(async (entry) => {
      if (entry.action === 'LEADERBOARD_SEASON_CLOSED') throw new Error('hỏng');
      await original(entry);
    });
    try {
      expect((await run()).body.data.status).toBe('FAILED');
    } finally {
      spy.mockRestore();
    }
    expect((await season(YEAR)).status).toBe('ACTIVE');
    expect(await winners()).toHaveLength(0);
    expect(await season(YEAR + 1)).toBeUndefined();
  });

  it('stores the Top 10 with ties and prizes, closes the season and opens the new one', async () => {
    at(`${YEAR + 1}-01-01T00:20:00+07:00`);
    const res = await run();
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({
      status: 'SUCCESS',
      resultLines: [`Chốt mùa giải ${YEAR}: 12 người trúng thưởng.`, `Mở mùa giải ${YEAR + 1}.`],
    });

    const rows = await winners();
    expect(rows.map((r) => [r.rank_position, r.dp_total, r.prize])).toEqual([
      [1, 1000, 'Nhất'],
      [1, 1000, 'Nhất'],
      [3, 900, 'Ba'],
      [4, 800, 'Top mười'],
      [5, 700, 'Top mười'],
      [6, 600, 'Top mười'],
      [7, 500, 'Top mười'],
      [8, 400, 'Top mười'],
      [9, 350, 'Top mười'],
      [10, 200, 'Top mười'],
      [10, 200, 'Top mười'],
      [10, 200, 'Top mười'],
    ]);
    expect(rows[2].member_id).toBe(members[2]);
    expect(rows.map((r) => r.member_id)).not.toContain(members[12]);

    const closed = await season(YEAR);
    expect(closed).toMatchObject({ status: 'CLOSED', closed_by: adminId });
    expect(closed.closed_at?.toISOString()).toBe(`${YEAR}-12-31T17:20:00.000Z`);
    expect(await season(YEAR + 1)).toMatchObject({ status: 'ACTIVE', prize_top1: null });
    expect(await closeAudits()).toEqual([{ actor_id: adminId, entity_id: seasonId }]);
  });

  it('changes nothing when run again', async () => {
    at(`${YEAR + 1}-01-02T00:20:00+07:00`);
    const before = await winners();
    const res = await run();
    expect(res.body.data.resultLines).toEqual(['Không có mùa giải cần chốt.']);
    expect(await winners()).toEqual(before);
    expect(await closeAudits()).toHaveLength(1);
  });

  it('tells each winner their place and prize once, and the admins once', async () => {
    const personal = await inbox();
    expect(personal).toHaveLength(12);
    expect(new Set(personal.map((n) => n.user_id)).size).toBe(12);
    expect(personal.find((n) => n.user_id === members[2])).toMatchObject({
      title: `TOP 3 · THE BOARD ${YEAR}`,
      body: `Bạn kết thúc mùa ${YEAR} ở hạng 3 với 900 DP. Phần thưởng: Ba.`,
      payload: { seasonYear: YEAR },
    });
    expect(personal.map((n) => n.user_id)).not.toContain(members[12]);
    expect(await staffInbox()).toEqual([
      {
        to_role: 'ADMIN',
        title: `Đã chốt bảng xếp hạng ${YEAR}`,
        body: '12 học viên trúng thưởng.',
      },
    ]);
  });

  it('catches up after missed days and starts a season prepared ahead, keeping its prizes', async () => {
    await ownerQuery(
      `INSERT INTO leaderboard_seasons (tenant_id, season_year, starts_at, ends_at, status, prize_top1)
       VALUES ($1, $2::int, make_timestamptz($2::int, 1, 1, 0, 0, 0, 'Asia/Ho_Chi_Minh'),
               make_timestamptz($2::int + 1, 1, 1, 0, 0, 0, 'Asia/Ho_Chi_Minh'), 'UPCOMING', 'Quà chuẩn bị trước')`,
      [ctx.tenantId, YEAR + 2],
    );
    at(`${YEAR + 2}-01-05T09:00:00+07:00`);
    const job = jobs.find((j) => j.key === JOB)!;
    const result = await runJob(job, ctx.tenantId, null, ctx.services.audit); // the scheduler path
    // The year after YEAR only holds the 5000 DP posted at its first midnight.
    expect(result).toMatchObject({
      status: 'SUCCESS',
      resultLines: [`Chốt mùa giải ${YEAR + 1}: 1 người trúng thưởng.`, `Mở mùa giải ${YEAR + 2}.`],
    });
    expect(await season(YEAR + 1)).toMatchObject({ status: 'CLOSED', closed_by: null });
    expect(await season(YEAR + 2)).toMatchObject({ status: 'ACTIVE', prize_top1: 'Quà chuẩn bị trước' });
    // That season had no prize configured.
    const last = (await inbox()).filter((n) => n.payload.seasonYear === YEAR + 1);
    expect(last).toHaveLength(1);
    expect(last[0].body).toContain('Phần thưởng: sẽ được thông báo sau.');
    expect((await staffInbox()).at(-1)?.body).toBe(
      '1 học viên trúng thưởng. 1 người chưa có phần thưởng được cấu hình.',
    );
  });

  it('skips learners when the template is switched off but still tells the admins', async () => {
    await ownerQuery(
      `UPDATE notification_templates SET is_enabled = false WHERE event_type = 'LEADERBOARD_TOP'`,
    );
    await dp(members[0], 10, `${YEAR + 2}-03-01T05:00:00Z`);
    at(`${YEAR + 3}-01-01T00:20:00+07:00`);
    const before = (await inbox()).length;
    expect((await run()).body.data.status).toBe('SUCCESS');
    expect(await inbox()).toHaveLength(before);
    expect((await staffInbox()).at(-1)?.title).toBe(`Đã chốt bảng xếp hạng ${YEAR + 2}`);
  });

  it('is registered to run every day', () => {
    expect(jobs).toContainEqual(expect.objectContaining({ key: JOB, cron: '20 0 * * *' }));
  });

  it('lets every registered job be recorded in batch_runs', async () => {
    for (const job of jobs) {
      const res = await run(job.key);
      expect([job.key, res.status, res.body.data?.status]).toEqual([job.key, 200, 'SUCCESS']);
    }
  });
});
