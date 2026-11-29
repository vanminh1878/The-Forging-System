import { beforeAll, describe, expect, it } from 'vitest';
import {
  bearer,
  bootTestApp,
  createStaff,
  DEFAULT_PASSWORD,
  login,
  nextPhone,
  ownerQuery,
  registerMember,
} from '../helpers/test-app';
import type { TestContext } from '../helpers/test-app';

describe('inactive account (AUTH-10)', () => {
  let ctx: TestContext;

  beforeAll(async () => {
    ctx = await bootTestApp();
    await ownerQuery(
      `UPDATE branches SET address = '12 Lê Lợi, Quận 1', opening_hours = '06:00 - 22:00' WHERE code = 'Q1'`,
    );
  });

  const signIn = (identifier: string, password = DEFAULT_PASSWORD) =>
    ctx.api.post('/api/v1/auth/login').send({ identifier, password });
  /** A signed-in learner of branch Q7 who then turns INACTIVE. */
  const turnedInactive = async () => {
    const m = await registerMember(ctx.api, { fullName: 'Phạm Quay Lại' });
    const session = await login(ctx.api, m.phone);
    await ctx.tx(() =>
      ctx.services.points.award({ memberId: m.userId, source: 'OPENING', dp: 640, marks: 85, note: 'Đầu' }),
    );
    await ownerQuery(
      `UPDATE members SET status = 'INACTIVE', status_since = now(),
              home_branch_id = (SELECT id FROM branches WHERE code = 'Q7') WHERE user_id = $1`,
      [m.userId],
    );
    return { ...m, ...session };
  };

  it('answers sign-in with the record and the front desks, home branch first', async () => {
    const m = await turnedInactive();
    const res = await signIn(m.phone);
    expect(res.status).toBe(403);
    expect(res.body.error.code).toBe('ACCOUNT_INACTIVE');
    expect(res.body.error.message).toContain('liên hệ lễ tân');
    expect(res.body.error.details).toEqual({
      fullName: 'Phạm Quay Lại',
      memberCode: expect.stringMatching(/^HVP/),
      dpBalance: 640,
      marksBalance: 85,
      rankName: expect.any(String),
      branches: [
        { name: 'HVP Boxing - Riverside', address: null, openingHours: null, isHome: true },
        {
          name: 'HVP Boxing - The Corner',
          address: '12 Lê Lợi, Quận 1',
          openingHours: '06:00 - 22:00',
          isHome: false,
        },
      ],
    });
  });

  it('reveals nothing to a wrong password', async () => {
    const m = await turnedInactive();
    const res = await signIn(m.phone, 'Sai-mat-khau-1');
    expect([res.status, res.body.error.code]).toEqual([401, 'INVALID_CREDENTIALS']);
    expect(res.body.error.details).toBeUndefined();
  });

  it('hides closed branches', async () => {
    const m = await turnedInactive();
    await ownerQuery(`UPDATE branches SET is_active = false WHERE code = 'Q1'`);
    try {
      const names = (await signIn(m.phone)).body.error.details.branches.map((b: { name: string }) => b.name);
      expect(names).toEqual(['HVP Boxing - Riverside']);
    } finally {
      await ownerQuery(`UPDATE branches SET is_active = true WHERE code = 'Q1'`);
    }
  });

  it('cuts off a live session at once, including the refresh', async () => {
    const m = await turnedInactive();
    for (const url of ['/api/v1/auth/me', '/api/v1/me/membership', '/api/v1/me/armory/wallet']) {
      const res = await ctx.api.get(url).set(bearer(m.token));
      expect([url, res.status, res.body.error.code]).toEqual([url, 403, 'ACCOUNT_INACTIVE']);
      expect(res.body.error.details.dpBalance).toBe(640);
    }
    const register = await ctx.api
      .post('/api/v1/auth/devices')
      .set(bearer(m.token))
      .send({ token: 'push-token-1', platform: 'ANDROID' });
    expect(register.body.error.code).toBe('ACCOUNT_INACTIVE');
    const refresh = await ctx.api.post('/api/v1/auth/refresh').send({ refreshToken: m.refreshToken });
    expect([refresh.status, refresh.body.error.code]).toEqual([403, 'ACCOUNT_INACTIVE']);
    expect(refresh.body.error.details.fullName).toBe('Phạm Quay Lại');
  });

  it('still lets them sign out and stop push', async () => {
    const m = await turnedInactive();
    const device = await ctx.api
      .delete('/api/v1/auth/devices')
      .set(bearer(m.token))
      .send({ token: 'push-token-2' });
    expect(device.status).toBeLessThan(300);
    const out = await ctx.api
      .post('/api/v1/auth/logout')
      .set(bearer(m.token))
      .send({ refreshToken: m.refreshToken });
    expect(out.status).toBeLessThan(300);
    const refresh = await ctx.api.post('/api/v1/auth/refresh').send({ refreshToken: m.refreshToken });
    expect(refresh.body.error.code).toBe('REFRESH_INVALID');
  });

  it('restores access once reactivated, and never affects staff or other learners', async () => {
    const m = await turnedInactive();
    const other = await registerMember(ctx.api);
    const staff = await createStaff({ role: 'RECEPTIONIST', fullName: 'Lễ tân', phone: nextPhone() });
    const desk = await login(ctx.api, staff.phone);
    expect((await ctx.api.get('/api/v1/auth/me').set(bearer(other.token))).status).toBe(200);
    expect((await ctx.api.get('/api/v1/auth/me').set(bearer(desk.token))).status).toBe(200);

    await ownerQuery(`UPDATE members SET status = 'ACTIVE' WHERE user_id = $1`, [m.userId]);
    expect((await ctx.api.get('/api/v1/auth/me').set(bearer(m.token))).status).toBe(200);
    expect((await signIn(m.phone)).status).toBe(200);
  });
});
