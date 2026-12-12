import { Router } from 'express';
import { z } from 'zod';
import { authOf, created, handle, ok } from '../../common/http/handler';
import { pageMeta, paginationQuery, toPage } from '../../common/http/pagination';
import { requireAuth, requireRoles } from '../../common/middlewares/auth.middleware';
import { validate } from '../../common/middlewares/validate.middleware';
import { Role, RoleGroup } from '../../shared/roles';
import type { UserDirectory } from '../members/user-directory';
import type { RankService } from './rank.service';

const decisionBody = z.object({
  result: z.enum(['PASS', 'FAIL']),
  note: z.string().trim().max(500).optional(),
});
const idParam = z.object({ id: z.string().uuid() });
const queueQuery = paginationQuery.extend({
  status: z.enum(['OPEN', 'ALL']).default('OPEN'),
  approverRole: z.enum(['COACH', 'HEAD_COACH', 'ADMIN']).optional(),
});
const rankConfigBody = z.object({
  minActiveMonths: z.number().int().min(0).max(120),
  requiresTrial: z.boolean(),
  approvalRole: z.enum(['COACH', 'HEAD_COACH', 'ADMIN']).nullable(),
  reason: z.string().trim().min(3).max(500),
});
const rollbackRankConfigBody = z.object({
  auditId: z.number().int().positive(),
  reason: z.string().trim().min(3).max(500),
});

/** Rank progression: learner views (/me/...) and the examiner queue (/rank-trials). */
export function rankRoutes(service: RankService, directory: UserDirectory): Router {
  const r = Router();
  r.use(requireAuth);

  // ---- learner ----
  r.get(
    '/me/rank',
    requireRoles(Role.MEMBER),
    handle(async (req) => ok(await service.progressFor(authOf(req).userId))),
  );
  r.get(
    '/me/badges',
    requireRoles(Role.MEMBER),
    handle(async (req) => ok(await service.badges(authOf(req).userId))),
  );
  r.get(
    '/me/rank-history',
    requireRoles(Role.MEMBER),
    handle(async (req) => ok(await service.history(authOf(req).userId))),
  );
  r.get(
    '/me/rank-trials',
    requireRoles(Role.MEMBER),
    handle(async (req) => ok(await service.listTrials({ memberId: authOf(req).userId }))),
  );
  r.post(
    '/me/rank-trials',
    requireRoles(Role.MEMBER),
    handle(async (req) => created(await service.requestTrial(authOf(req).userId))),
  );
  r.get(
    '/ranks',
    handle(async () => ok(await service.listRanks())),
  );
  r.patch(
    '/admin/ranks/:id/configuration',
    requireRoles(...RoleGroup.ADMINS),
    validate({ params: idParam, body: rankConfigBody }),
    handle(async (req) =>
      ok(await service.updateConfiguration(req.params.id, req.body, authOf(req).userId, req.body.reason)),
    ),
  );
  r.post(
    '/admin/ranks/:id/configuration/rollback',
    requireRoles(...RoleGroup.ADMINS),
    validate({ params: idParam, body: rollbackRankConfigBody }),
    handle(async (req) =>
      ok(
        await service.rollbackConfiguration(
          req.params.id,
          req.body.auditId,
          authOf(req).userId,
          req.body.reason,
        ),
      ),
    ),
  );

  // ---- examiners (coach / head coach / admin) ----
  r.get(
    '/rank-trials',
    requireRoles(...RoleGroup.COACHING_STAFF),
    validate({ query: queueQuery }),
    handle(async (req) => {
      const q = req.query as unknown as z.infer<typeof queueQuery>;
      const page = toPage(q);
      const { items, total } = await service.trialQueue({
        status: q.status === 'OPEN' ? ['PENDING', 'SCHEDULED'] : undefined,
        approverRole: q.approverRole,
        roles: authOf(req).roles,
        limit: page.limit,
        offset: page.offset,
      });
      return ok(items, pageMeta(page, total));
    }),
  );
  r.get(
    '/rank-trials/:id',
    requireRoles(...RoleGroup.COACHING_STAFF),
    validate({ params: idParam }),
    handle(async (req) => ok(await service.trialDetail(req.params.id, authOf(req).roles))),
  );
  r.post(
    '/rank-trials/:id/decision',
    requireRoles(...RoleGroup.COACHING_STAFF),
    validate({ params: idParam, body: decisionBody }),
    handle(async (req) => {
      const auth = authOf(req);
      const out = await service.decideTrial({
        trialId: req.params.id,
        result: req.body.result,
        note: req.body.note,
        by: auth.userId,
        byName: await directory.actorLabel(auth.userId, auth.roles),
        roles: auth.roles,
      });
      return ok(out);
    }),
  );
  return r;
}
