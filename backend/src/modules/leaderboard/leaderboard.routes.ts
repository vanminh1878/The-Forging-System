import { Router } from 'express';
import type { Request } from 'express';
import { z } from 'zod';
import { authOf, handle, ok } from '../../common/http/handler';
import { requireAuth, requireRoles } from '../../common/middlewares/auth.middleware';
import { validate } from '../../common/middlewares/validate.middleware';
import { Role, RoleGroup } from '../../shared/roles';
import type { LeaderboardSeasonService } from './leaderboard-season.service';
import { DEFAULT_TOP, MAX_TOP } from './leaderboard.rules';
import type { LeaderboardService } from './leaderboard.service';
import { awardBody, seasonConfigBody, seasonParam, winnerParam } from './leaderboard.validation';

const boardQuery = z.object({
  year: z.coerce.number().int().min(2000).max(2200).optional(),
  top: z.coerce.number().int().min(1).max(MAX_TOP).default(DEFAULT_TOP),
});

/** The member looking at a board, or null for staff. */
const viewerOf = (req: Request): string | null => {
  const auth = authOf(req);
  return auth.roles.includes(Role.MEMBER) ? auth.userId : null;
};

export function leaderboardRoutes(service: LeaderboardService, seasons: LeaderboardSeasonService): Router {
  const r = Router();
  r.use(requireAuth);

  // Open to every signed-in member and to staff; only a member gets a `me` block.
  r.get(
    '/leaderboard/dp',
    requireRoles(Role.MEMBER, ...RoleGroup.STAFF),
    validate({ query: boardQuery }),
    handle(async (req) => {
      const q = req.query as unknown as z.infer<typeof boardQuery>;
      return ok(await service.yearly(q.year, q.top, viewerOf(req)));
    }),
  );
  r.get(
    '/leaderboard/seasons',
    requireRoles(Role.MEMBER, ...RoleGroup.STAFF),
    handle(async () => ok(await service.seasons())),
  );
  r.get(
    '/leaderboard/seasons/:year/winners',
    requireRoles(Role.MEMBER, ...RoleGroup.STAFF),
    validate({ params: seasonParam }),
    handle(async (req) => {
      const { year } = req.params as unknown as z.infer<typeof seasonParam>;
      return ok(await service.results(year, viewerOf(req)));
    }),
  );

  r.get(
    '/admin/leaderboard/seasons',
    requireRoles(...RoleGroup.ADMINS),
    handle(async () => ok(await seasons.list())),
  );
  r.put(
    '/admin/leaderboard/seasons/:year',
    requireRoles(...RoleGroup.ADMINS),
    validate({ params: seasonParam, body: seasonConfigBody }),
    handle(async (req) => {
      const { year } = req.params as unknown as z.infer<typeof seasonParam>;
      const body = req.body as z.infer<typeof seasonConfigBody>;
      return ok(await seasons.configure(year, body.prizes, body.reason, authOf(req).userId));
    }),
  );
  r.get(
    '/admin/leaderboard/seasons/:year/winners',
    requireRoles(...RoleGroup.ADMINS),
    validate({ params: seasonParam }),
    handle(async (req) => {
      const { year } = req.params as unknown as z.infer<typeof seasonParam>;
      return ok(await seasons.winners(year));
    }),
  );
  r.post(
    '/admin/leaderboard/winners/:winnerId/award',
    requireRoles(...RoleGroup.ADMINS),
    validate({ params: winnerParam, body: awardBody }),
    handle(async (req) => {
      const body = req.body as z.infer<typeof awardBody>;
      return ok(await seasons.award(req.params.winnerId, body.note, authOf(req).userId));
    }),
  );
  return r;
}
