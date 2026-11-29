import { Router } from 'express';
import { z } from 'zod';
import { authOf, handle, ok } from '../../common/http/handler';
import { requireAuth, requireRoles } from '../../common/middlewares/auth.middleware';
import { validate } from '../../common/middlewares/validate.middleware';
import { Role, RoleGroup } from '../../shared/roles';
import type { LeaderboardSeasonService } from './leaderboard-season.service';
import { DEFAULT_TOP, MAX_TOP } from './leaderboard.rules';
import type { LeaderboardService } from './leaderboard.service';
import { seasonConfigBody, seasonParam } from './leaderboard.validation';

const boardQuery = z.object({
  year: z.coerce.number().int().min(2000).max(2200).optional(),
  top: z.coerce.number().int().min(1).max(MAX_TOP).default(DEFAULT_TOP),
});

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
      const auth = authOf(req);
      const viewerId = auth.roles.includes(Role.MEMBER) ? auth.userId : null;
      return ok(await service.yearly(q.year, q.top, viewerId));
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
  return r;
}
