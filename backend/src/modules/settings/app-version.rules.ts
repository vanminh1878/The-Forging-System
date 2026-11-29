import { badRequest } from '../../common/errors/app-error';
import type { ConfigChangedEvent } from '../../shared/events';
import type { SettingsService } from './settings.service';

export const APP_PLATFORMS = ['ANDROID', 'IOS'] as const;
export type AppPlatform = (typeof APP_PLATFORMS)[number];

export interface AppRelease {
  /** Newest build on the store; 0 = nothing to announce. */
  latestBuild: number;
  /** Builds below this one must update before they can be used; 0 = none. */
  minBuild: number;
  /** Empty when no store page is configured. */
  storeUrl: string;
}

const prefix = (platform: AppPlatform) => `app.${platform.toLowerCase()}`;

/** What an app of [platform] needs to know to decide whether to update. */
export async function appRelease(
  settings: Pick<SettingsService, 'get' | 'getNumber'>,
  platform: AppPlatform,
): Promise<AppRelease> {
  return {
    latestBuild: await settings.getNumber(`${prefix(platform)}_latest_build`),
    minBuild: await settings.getNumber(`${prefix(platform)}_min_build`),
    storeUrl: String(await settings.get<string>(`${prefix(platform)}_store_url`)),
  };
}

/** The latest/min keys of the platform [key] belongs to; null for any other setting. */
export function appBuildKeyPair(key: string): { latest: string; min: string } | null {
  const match = /^app\.(android|ios)_(latest|min)_build$/.exec(key);
  if (!match) return null;
  return { latest: `app.${match[1]}_latest_build`, min: `app.${match[1]}_min_build` };
}

export function checkBuildPair(latest: number, min: number): void {
  if (min > latest) {
    throw badRequest('Bản tối thiểu không được lớn hơn bản mới nhất.', undefined, 'MIN_BUILD_ABOVE_LATEST');
  }
}

/** The platform that just got a newer build to announce; null when the change is anything else. */
export function releasedPlatform(change: ConfigChangedEvent): AppPlatform | null {
  const platform = APP_PLATFORMS.find((p) => change.key === `${prefix(p)}_latest_build`);
  if (!platform) return null;
  return Number(change.after) > Number(change.before) ? platform : null;
}
