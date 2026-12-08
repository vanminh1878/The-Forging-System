import { Router } from 'express';
import { z } from 'zod';
import { authOf, handle, ok } from '../../common/http/handler';
import { requireAuth, requireRoles } from '../../common/middlewares/auth.middleware';
import { validate } from '../../common/middlewares/validate.middleware';
import { RoleGroup } from '../../shared/roles';
import type { DashboardService } from './dashboard.service';

const dashboardQuery = z.object({
  period: z.enum(['WEEK', 'MONTH']).default('MONTH'),
  branchId: z.string().uuid().optional(),
});
const riskQuery = z.object({
  branchId: z.string().uuid().optional(),
  q: z.string().trim().max(100).optional(),
});
const memberParam = z.object({ memberId: z.string().uuid() });

export function dashboardRoutes(service: DashboardService): Router {
  const r = Router();
  r.get(
    '/admin/dashboard',
    requireAuth,
    requireRoles(...RoleGroup.ADMINS),
    validate({ query: dashboardQuery }),
    handle(async (req) => {
      const q = req.query as unknown as z.infer<typeof dashboardQuery>;
      return ok(await service.summary(q.period, q.branchId));
    }),
  );
  r.post(
    '/admin/dashboard/risks/:memberId/remind',
    requireAuth,
    requireRoles(...RoleGroup.ADMINS),
    validate({ params: memberParam, query: dashboardQuery.pick({ branchId: true }) }),
    handle(async (req) =>
      ok(
        await service.remindRiskMember(
          req.params.memberId,
          authOf(req).userId,
          req.query.branchId as string | undefined,
        ),
      ),
    ),
  );
  r.get(
    '/admin/dashboard/risks',
    requireAuth,
    requireRoles(...RoleGroup.ADMINS),
    validate({ query: riskQuery }),
    handle(async (req) => {
      const q = req.query as unknown as z.infer<typeof riskQuery>;
      return ok(await service.riskMembers(q.q, q.branchId));
    }),
  );
  return r;
}
