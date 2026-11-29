import { AppError } from '../../common/errors/app-error';
import { INACTIVE_ACCOUNT_MESSAGE } from '../members/member.types';
import type { AuthRepository } from './auth.repository';

/**
 * AUTH-10: the refusal an INACTIVE learner gets from sign-in, token refresh and every protected
 * route. `details` feeds the app's "account inactive" screen, so it is only built after the caller
 * proved who they are (password or token).
 */
export async function accountInactiveError(repo: AuthRepository, userId: string): Promise<AppError> {
  const account = await repo.inactiveAccountOf(userId);
  return new AppError(403, 'ACCOUNT_INACTIVE', INACTIVE_ACCOUNT_MESSAGE, account ?? undefined);
}
