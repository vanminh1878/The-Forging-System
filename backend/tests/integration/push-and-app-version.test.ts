import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest';
import { ConsolePushProvider } from '../../src/modules/notifications/push.provider';
import { bearer, bootTestApp, createStaff, login, nextPhone, registerMember } from '../helpers/test-app';
import type { TestContext } from '../helpers/test-app';

describe('push to staff and app releases', () => {
  let ctx: TestContext;
  let admin: string;
  let reception: string;
  let member: string;
  const send = vi.spyOn(ConsolePushProvider.prototype, 'send');

  const device = (token: string, deviceToken: string, platform: 'ANDROID' | 'IOS') =>
    ctx.api
      .post('/api/v1/auth/devices')
      .set(bearer(token))
      .send({ token: deviceToken, platform, provider: 'FCM' });
  const set = (key: string, value: unknown, t = admin) =>
    ctx.api.put(`/api/v1/admin/settings/${key}`).set(bearer(t)).send({ value, reason: 'Phát hành bản mới' });
  const version = (platform: string) => ctx.api.get(`/api/v1/app/version?platform=${platform}`);
  /** Tokens of every push sent since the last reset, sorted. */
  const pushed = () => send.mock.calls.flatMap(([tokens]) => tokens).sort();

  beforeAll(async () => {
    ctx = await bootTestApp();
    const a = await createStaff({ role: 'ADMIN', fullName: 'Admin', phone: nextPhone() });
    admin = (await login(ctx.api, a.phone)).token;
    const r = await createStaff({ role: 'RECEPTIONIST', fullName: 'Lễ tân', phone: nextPhone() });
    reception = (await login(ctx.api, r.phone)).token;
    member = (await registerMember(ctx.api)).token;
    expect((await device(admin, 'admin-ios-token', 'IOS')).status).toBeLessThan(300);
    expect((await device(reception, 'reception-android-token', 'ANDROID')).status).toBeLessThan(300);
    expect((await device(member, 'member-android-token', 'ANDROID')).status).toBeLessThan(300);
  });

  afterAll(() => send.mockRestore());

  it('pushes a staff inbox notification to the devices of that role only', async () => {
    send.mockClear();
    await ctx.tx(() =>
      ctx.services.notifications.notifyStaff('RECEPTIONIST', 'RENEWAL_REQUEST', 'TIÊU ĐỀ', 'Nội dung'),
    );
    await vi.waitFor(() => expect(pushed()).toEqual(['reception-android-token']));

    send.mockClear();
    await ctx.tx(() =>
      ctx.services.notifications.notifyStaff('ADMIN', 'RANK_TRIAL_ADMIN', 'TIÊU ĐỀ', 'Nội dung'),
    );
    await vi.waitFor(() => expect(pushed()).toEqual(['admin-ios-token']));
  });

  it('tells anyone, signed in or not, which build is current', async () => {
    const res = await version('ANDROID');
    expect(res.status).toBe(200);
    expect(res.body.data).toEqual({
      latestBuild: 0,
      minBuild: 0,
      storeUrl: expect.stringContaining('play.google.com'),
    });
    expect((await version('WEB')).status).toBe(400);
    expect((await ctx.api.get('/api/v1/app/version')).status).toBe(400);
  });

  it('lets only an admin publish a build, and pushes it to that platform once', async () => {
    expect((await set('app.android_latest_build', 120, reception)).status).toBe(403);
    expect((await set('app.android_latest_build', -1)).status).toBe(400);
    expect((await set('app.android_store_url', 5)).status).toBe(400);
    expect((await set('app.android_store_url', 'x'.repeat(501))).status).toBe(400);
    send.mockClear();

    expect((await set('app.android_latest_build', 120)).status).toBe(204);
    await vi.waitFor(() => expect(pushed()).toEqual(['member-android-token', 'reception-android-token']));
    expect(send.mock.calls[0][1].data).toEqual({ event: 'APP_UPDATE' });
    expect((await version('ANDROID')).body.data.latestBuild).toBe(120);

    // Saving the same number, or going back, announces nothing.
    send.mockClear();
    await set('app.android_latest_build', 120);
    await set('app.android_latest_build', 119);
    expect(send).not.toHaveBeenCalled();
  });

  it('never accepts a minimum build above the latest one', async () => {
    const refused = await set('app.android_min_build', 500);
    expect([refused.status, refused.body.error.code]).toEqual([400, 'MIN_BUILD_ABOVE_LATEST']);
    expect((await set('app.android_min_build', 100)).status).toBe(204);
    const lowered = await set('app.android_latest_build', 99);
    expect(lowered.body.error.code).toBe('MIN_BUILD_ABOVE_LATEST');
    expect((await version('ANDROID')).body.data.minBuild).toBe(100);
  });
});
