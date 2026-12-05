import { notFound } from '../../common/errors/app-error';
import { clock } from '../../common/utils/clock';
import type { HomeRepository } from './home.repository';

export class HomeService {
  constructor(private readonly repo: HomeRepository) {}

  async summary(memberId: string) {
    const member = await this.repo.summary(memberId);
    if (!member) throw notFound('Member');
    const now = clock.now();
    const [nextSession, openChallenges] = await Promise.all([
      this.repo.nextSession(memberId, now),
      this.repo.openChallenges(memberId, now),
    ]);
    return { ...member, nextSession, openChallenges };
  }
}
