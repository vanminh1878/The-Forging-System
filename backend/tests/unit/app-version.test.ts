import { describe, expect, it, vi } from 'vitest';
import { pushBannerUrl } from '../../src/modules/notifications/notification.events';
import { FcmPushProvider } from '../../src/modules/notifications/push.provider';
import {
  appBuildKeyPair,
  appRelease,
  checkBuildPair,
  releasedPlatform,
} from '../../src/modules/settings/app-version.rules';

describe('app releases', () => {
  const change = (key: string, before: unknown, after: unknown) => ({ key, before, after });

  it('announces only a newer latest build, for its own platform', () => {
    expect(releasedPlatform(change('app.android_latest_build', 0, 101))).toBe('ANDROID');
    expect(releasedPlatform(change('app.ios_latest_build', 5, 6))).toBe('IOS');
    expect(releasedPlatform(change('app.android_latest_build', 101, 100))).toBeNull();
    expect(releasedPlatform(change('app.android_latest_build', 101, 101))).toBeNull();
    expect(releasedPlatform(change('app.android_min_build', 0, 101))).toBeNull();
    expect(releasedPlatform(change('points.attitude_dp', 1, 2))).toBeNull();
  });

  it('refuses a minimum build above the latest one', () => {
    expect(() => checkBuildPair(10, 10)).not.toThrow();
    expect(() => checkBuildPair(10, 9)).not.toThrow();
    expect(() => checkBuildPair(10, 11)).toThrow(expect.objectContaining({ code: 'MIN_BUILD_ABOVE_LATEST' }));
    expect(appBuildKeyPair('app.ios_min_build')).toEqual({
      latest: 'app.ios_latest_build',
      min: 'app.ios_min_build',
    });
    expect(appBuildKeyPair('app.ios_store_url')).toBeNull();
  });

  it('reads the settings of the asked platform', async () => {
    const values: Record<string, unknown> = {
      'app.ios_latest_build': 7,
      'app.ios_min_build': 3,
      'app.ios_store_url': 'https://testflight.apple.com/join/x',
    };
    const settings = {
      get: async <T>(key: string) => values[key] as T,
      getNumber: async (key: string) => Number(values[key]),
    };
    expect(await appRelease(settings, 'IOS')).toEqual({
      latestBuild: 7,
      minBuild: 3,
      storeUrl: 'https://testflight.apple.com/join/x',
    });
  });
});

describe('push banners', () => {
  it('points at the picture of the event, only over HTTPS', () => {
    expect(pushBannerUrl('SESSION_CANCELLED', 'https://api.example.com/')).toBe(
      'https://api.example.com/static/push/cancelled.png',
    );
    expect(pushBannerUrl('APP_UPDATE', 'https://api.example.com')).toBe(
      'https://api.example.com/static/push/update.png',
    );
    expect(pushBannerUrl('SESSION_CANCELLED', 'http://localhost:4000')).toBeUndefined();
    expect(pushBannerUrl('EXAM', 'https://api.example.com')).toBeUndefined();
  });

  it('is sent to Firebase as the notification image', async () => {
    const send = vi.fn().mockResolvedValue({ responses: [{ success: true }] });
    const provider = new FcmPushProvider(() => ({ sendEachForMulticast: send }));
    await provider.send(['t'], { title: 'T', body: 'B', imageUrl: 'https://api.example.com/a.png' });
    expect(send).toHaveBeenCalledWith(
      expect.objectContaining({
        notification: { title: 'T', body: 'B', imageUrl: 'https://api.example.com/a.png' },
      }),
    );
  });
});
