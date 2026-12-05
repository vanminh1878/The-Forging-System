import { Router } from 'express';
import { authOf, handle, ok } from '../../common/http/handler';
import { requireAuth, requireRoles } from '../../common/middlewares/auth.middleware';
import { Role } from '../../shared/roles';
import type { HomeService } from './home.service';

export function homeRoutes(service: HomeService): Router {
  const r = Router();
  r.get(
    '/me/home',
    requireAuth,
    requireRoles(Role.MEMBER),
    handle(async (req) => ok(await service.summary(authOf(req).userId))),
  );
  return r;
}
