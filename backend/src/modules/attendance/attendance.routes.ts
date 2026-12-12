import { Router } from 'express';
import { z } from 'zod';
import { authOf, handle, ok } from '../../common/http/handler';
import { toPage } from '../../common/http/pagination';
import { requireAuth, requireRoles } from '../../common/middlewares/auth.middleware';
import { validate } from '../../common/middlewares/validate.middleware';
import { Role, RoleGroup } from '../../shared/roles';
import type { AttendanceService } from './attendance.service';
import type { AttendanceQueryService } from './attendance-query.service';
import {
  academyResultBody,
  bulkAcademyBody,
  bulkReviewBody,
  historyQuery,
  noteBody,
  reviewBody,
  workLogQuery,
} from './attendance.validation';
import type {
  AcademyResultInput,
  BulkAcademyInput,
  BulkReviewInput,
  ReviewInput,
} from './attendance.validation';

const sessionParams = z.object({ sessionId: z.string().uuid() });
const params = sessionParams.extend({ memberId: z.string().uuid() });

/** Coach attendance review (ATT-03..05): always limited to sessions where the caller is the session's coach. */
export function attendanceRoutes(service: AttendanceService, queries: AttendanceQueryService): Router {
  const r = Router();
  r.use(requireAuth);

  r.get(
    '/coach/attendance-history',
    requireRoles(...RoleGroup.COACHES),
    validate({ query: historyQuery }),
    handle(async (req) => {
      const q = req.query as unknown as z.infer<typeof historyQuery>;
      const { items, meta } = await queries.coachHistory(authOf(req).userId, q, toPage(q));
      return ok(items, meta);
    }),
  );

  r.get(
    '/me/work-log',
    requireRoles(Role.MEMBER),
    validate({ query: workLogQuery }),
    handle(async (req) => {
      const q = req.query as unknown as z.infer<typeof workLogQuery>;
      const { items, meta } = await queries.workLog(authOf(req).userId, q, toPage(q));
      return ok(items, meta);
    }),
  );

  r.put(
    '/coach/sessions/:sessionId/attendances/:memberId/note',
    requireRoles(...RoleGroup.COACHES),
    validate({ params, body: noteBody }),
    handle(async (req) =>
      ok(
        await service.updateNote(
          authOf(req).userId,
          req.params.sessionId,
          req.params.memberId,
          (req.body as z.infer<typeof noteBody>).note,
        ),
      ),
    ),
  );

  r.put(
    '/coach/sessions/:sessionId/attendances/:memberId',
    requireRoles(...RoleGroup.COACHES),
    validate({ params, body: reviewBody }),
    handle(async (req) =>
      ok(
        await service.review(
          authOf(req).userId,
          req.params.sessionId,
          req.params.memberId,
          req.body as ReviewInput,
        ),
      ),
    ),
  );

  r.post(
    '/coach/sessions/:sessionId/attendances/bulk',
    requireRoles(...RoleGroup.COACHES),
    validate({ params: sessionParams, body: bulkReviewBody }),
    handle(async (req) =>
      ok(await service.reviewMany(authOf(req).userId, req.params.sessionId, req.body as BulkReviewInput)),
    ),
  );

  r.put(
    '/coach/sessions/:sessionId/attendances/:memberId/academy-result',
    requireRoles(...RoleGroup.COACHES),
    validate({ params, body: academyResultBody }),
    handle(async (req) =>
      ok(
        await service.recordAcademyResult(
          authOf(req).userId,
          req.params.sessionId,
          req.params.memberId,
          req.body as AcademyResultInput,
        ),
      ),
    ),
  );

  r.post(
    '/coach/sessions/:sessionId/academy-results/bulk',
    requireRoles(...RoleGroup.COACHES),
    validate({ params: sessionParams, body: bulkAcademyBody }),
    handle(async (req) =>
      ok(
        await service.recordAcademyResults(
          authOf(req).userId,
          req.params.sessionId,
          req.body as BulkAcademyInput,
        ),
      ),
    ),
  );

  r.get(
    '/coach/attitude-quota',
    requireRoles(...RoleGroup.COACHES),
    handle(async (req) => ok(await service.attitudeQuota(authOf(req).userId))),
  );
  return r;
}
