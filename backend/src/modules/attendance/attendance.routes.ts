import { Router } from 'express';
import { z } from 'zod';
import { authOf, handle, ok } from '../../common/http/handler';
import { requireAuth, requireRoles } from '../../common/middlewares/auth.middleware';
import { validate } from '../../common/middlewares/validate.middleware';
import { RoleGroup } from '../../shared/roles';
import type { AttendanceService } from './attendance.service';
import { reviewBody } from './attendance.validation';
import type { ReviewInput } from './attendance.validation';

const params = z.object({ sessionId: z.string().uuid(), memberId: z.string().uuid() });

/** Coach attendance review (ATT-03, ATT-04): always limited to sessions where the caller is the session's coach. */
export function attendanceRoutes(service: AttendanceService): Router {
  const r = Router();
  r.use(requireAuth);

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
  return r;
}
