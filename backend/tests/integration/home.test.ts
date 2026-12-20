import { afterEach, beforeAll, beforeEach, describe, expect, it } from 'vitest';

import { fixedClock, resetClock, setClock } from '../../src/common/utils/clock';
import { bearer, bootTestApp, createStaff, login, nextPhone, registerMember } from '../helpers/test-app';
import { ownerQuery } from '../helpers/test-app';
import type { TestContext } from '../helpers/test-app';

const NOW = new Date('2026-12-02T03:00:00Z');

describe('member home summary', () => {
  let ctx: TestContext;
  let token: string;
  let memberId: string;

  beforeAll(async () => {
    ctx = await bootTestApp();
  });

  beforeEach(async () => {
    setClock(fixedClock(NOW));
    const member = await registerMember(ctx.api, { fullName: 'Học viên Home' });
    token = member.token;
    memberId = member.userId;
  });

  afterEach(resetClock);

  it('returns the member summary with nullable session and no open challenges', async () => {
    const res = await ctx.api.get('/api/v1/me/home').set(bearer(token));

    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({
      fullName: 'Học viên Home',
      dpBalance: 0,
      marksBalance: 0,
      currentStreakWeeks: 0,
      longestStreakWeeks: 0,
      nextSession: null,
      openChallenges: [],
    });
  });

  it('rejects staff accounts', async () => {
    const staff = await createStaff({ role: 'COACH', fullName: 'Coach Home', phone: nextPhone() });
    const staffToken = (await login(ctx.api, staff.phone)).token;

    const res = await ctx.api.get('/api/v1/me/home').set(bearer(staffToken));
    expect(res.status).toBe(403);
  });

  it('requires authentication', async () => {
    expect((await ctx.api.get('/api/v1/me/home')).status).toBe(401);
  });

  it('prioritizes joined challenges, then newest open challenges, limiting the result to three', async () => {
    const rows = await ownerQuery<{ id: string; title: string }>(
      `INSERT INTO challenges (tenant_id,title,challenge_type,target,starts_at,ends_at,status,created_at)
       VALUES ($1,'Dang tap','WEEKLY',1,'2026-12-01T00:00:00Z','2026-12-10T00:00:00Z','OPEN','2090-01-01'),
              ($1,'Moi nhat','WEEKLY',1,'2026-12-01T00:00:00Z','2026-12-10T00:00:00Z','OPEN','2090-01-04'),
              ($1,'Da thuong','WEEKLY',1,'2026-12-01T00:00:00Z','2026-12-10T00:00:00Z','OPEN','2090-01-03'),
              ($1,'Cu hon','WEEKLY',1,'2026-12-01T00:00:00Z','2026-12-10T00:00:00Z','OPEN','2090-01-02')
       RETURNING id,title`,
      [ctx.tenantId],
    );
    const joined = rows.find((row) => row.title === 'Dang tap')!;
    const rewarded = rows.find((row) => row.title === 'Da thuong')!;
    await ownerQuery(
      `INSERT INTO challenge_participations (tenant_id,challenge_id,member_id,status)
       VALUES ($1,$2,$4,'JOINED'),($1,$3,$4,'REWARDED')`,
      [ctx.tenantId, joined.id, rewarded.id, memberId],
    );

    const res = await ctx.api.get('/api/v1/me/home').set(bearer(token));
    expect(res.status).toBe(200);
    expect(res.body.data.openChallenges.map((row: { title: string }) => row.title)).toEqual([
      'Dang tap', 'Moi nhat', 'Cu hon',
    ]);
  });

  it('aggregates balances, the nearest enrolled session, and current open challenges', async () => {
    const coach = await createStaff({ role: 'COACH', fullName: 'Coach Home', phone: nextPhone() });
    const [branch] = await ownerQuery<{ id: string; name: string }>(
      `SELECT id,name FROM branches WHERE tenant_id=$1 AND code='Q1'`,
      [ctx.tenantId],
    );
    const [classRow] = await ownerQuery<{ id: string }>(
      `INSERT INTO classes (tenant_id,branch_id,name,session_type_code,weekdays,start_time,duration_minutes)
       VALUES ($1,$2,'Lớp Home','GROUP','{1}','18:00',60) RETURNING id`,
      [ctx.tenantId, branch.id],
    );
    await ownerQuery(
      `INSERT INTO class_enrollments (tenant_id,class_id,member_id,start_date,status)
       VALUES ($1,$2,$3,'2026-01-01','ACTIVE')`,
      [ctx.tenantId, classRow.id, memberId],
    );
    const [session] = await ownerQuery<{ id: string }>(
      `INSERT INTO sessions (tenant_id,class_id,branch_id,session_type_code,coach_id,title,starts_at,ends_at,status)
       VALUES ($1,$2,$3,'GROUP',$4,'Boxing cơ bản','2026-12-03T11:00:00Z','2026-12-03T12:00:00Z','SCHEDULED') RETURNING id`,
      [ctx.tenantId, classRow.id, branch.id, coach.userId],
    );
    const [challenge] = await ownerQuery<{ id: string }>(
      `INSERT INTO challenges (tenant_id,title,challenge_type,target,reward_dp,reward_marks,starts_at,ends_at,status)
       VALUES ($1,'Tập đều mỗi tuần','WEEKLY',3,30,10,'2026-12-01T00:00:00Z','2026-12-10T00:00:00Z','OPEN') RETURNING id`,
      [ctx.tenantId],
    );
    await ownerQuery(
      `INSERT INTO challenge_participations (tenant_id,challenge_id,member_id,status,progress_value)
       VALUES ($1,$2,$3,'JOINED',1)`,
      [ctx.tenantId, challenge.id, memberId],
    );
    const [recentChallenge] = await ownerQuery<{ id: string }>(
      `INSERT INTO challenges (tenant_id,title,challenge_type,target,reward_dp,reward_marks,starts_at,ends_at,status)
       VALUES ($1,'Thử thách mới','WEEKLY',2,20,5,'2026-12-01T00:00:00Z','2026-12-12T00:00:00Z','OPEN') RETURNING id`,
      [ctx.tenantId],
    );
    await ctx.tx(async () => {
      await ctx.services.points.award({
        memberId,
        source: 'OPENING',
        dp: 240,
        marks: 80,
        note: 'Home fixture',
      });
    });
    await ownerQuery(`UPDATE members SET current_streak_weeks=4,longest_streak_weeks=8 WHERE user_id=$1`, [
      memberId,
    ]);

    const res = await ctx.api.get('/api/v1/me/home').set(bearer(token));

    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({
      dpBalance: 240,
      marksBalance: 80,
      currentStreakWeeks: 4,
      longestStreakWeeks: 8,
      nextSession: {
        id: session.id,
        title: 'Boxing cơ bản',
        branchName: branch.name,
        coachName: 'Coach Home',
        attendanceStatus: null,
      },
    });
    expect(res.body.data.openChallenges).toMatchObject([
      {
        id: challenge.id,
        title: 'Tập đều mỗi tuần',
        target: 3,
        rewardDp: 30,
        rewardMarks: 10,
        participationStatus: 'JOINED',
        progressValue: 1,
      },
      {
        id: recentChallenge.id,
        title: 'Thử thách mới',
        participationStatus: null,
        progressValue: null,
      },
    ]);
  });
});
