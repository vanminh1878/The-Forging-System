import { Router } from 'express';
import { z } from 'zod';
import { authOf, handle, ok } from '../../common/http/handler';
import { pageMeta, toPage } from '../../common/http/pagination';
import { requireAuth, requireRoles } from '../../common/middlewares/auth.middleware';
import { validate } from '../../common/middlewares/validate.middleware';
import { RoleGroup } from '../../shared/roles';
import type { DashboardService } from './dashboard.service';

const branchIds = z.string().max(3699).refine((value) => value === '' || value.split(',').every((id) => z.string().uuid().safeParse(id).success), 'Danh sách chi nhánh không hợp lệ.').optional();
const dashboardQuery = z.object({
  period: z.enum(['DAY', 'WEEK', 'MONTH']).default('MONTH'),
  date: z.string().date().optional(),
  branchId: z.string().uuid().optional(),
  branchIds,
  classId: z.string().uuid().optional(),
  chartMonth: z.string().regex(/^\d{4}-(0[1-9]|1[0-2])$/).refine((value) => z.string().date().safeParse(`${value}-01`).success).optional(),
});
const riskQuery = z.object({
  branchId: z.string().uuid().optional(),
  branchIds,
  q: z.string().trim().max(100).optional(),
  page: z.coerce.number().int().min(1).optional(),
  limit: z.coerce.number().int().min(1).max(100).optional(),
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
      return ok(await service.summary(q.period, q.branchId, q.date, q.classId, q.branchIds?.split(',').filter(Boolean), q.chartMonth));
    }),
  );
  r.post(
    '/admin/dashboard/risks/:memberId/remind',
    requireAuth,
    requireRoles(...RoleGroup.ADMINS),
    validate({ params: memberParam, query: dashboardQuery.pick({ branchId: true, branchIds: true }) }),
    handle(async (req) =>
      ok(
        await service.remindRiskMember(
          req.params.memberId,
          authOf(req).userId,
          req.query.branchId as string | undefined,
          (req.query.branchIds as string | undefined)?.split(',').filter(Boolean),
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
      const page = toPage({ page: q.page ?? 1, limit: q.limit ?? (q.page ? 20 : 100) });
      const result = await service.riskMembers(q.q, q.branchId, page.limit, page.offset, q.branchIds?.split(',').filter(Boolean));
      return ok(result.items, pageMeta(page, result.total));
    }),
  );
  return r;
}
