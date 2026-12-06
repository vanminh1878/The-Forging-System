import { randomUUID } from 'node:crypto';
import { afterEach, beforeAll, describe, expect, it } from 'vitest';
import { fixedClock, resetClock, setClock } from '../../src/common/utils/clock';
import { env } from '../../src/config/env';
import {
  bearer,
  bootTestApp,
  createStaff,
  login,
  nextPhone,
  ownerQuery,
  registerMember,
} from '../helpers/test-app';
import type { TestContext } from '../helpers/test-app';

const EVIDENCE = `${env.PUBLIC_BASE_URL}/files/evidence/abc.jpg`;

/**
 * MJOB-02: HVP Marks across the account states. Decided on 29/11/2026: a FROZEN account (package over)
 * keeps its Marks and may still redeem; only INACTIVE is blocked.
 */
describe('Marks of a frozen account (MJOB-02)', () => {
  let ctx: TestContext;
  let admin: string;
  let reception: string;
  let branchId: string;
  let rewardId: string;
  let packageId: string;

  beforeAll(async () => {
    ctx = await bootTestApp();
    const mk = async (role: 'ADMIN' | 'RECEPTIONIST') => {
      const s = await createStaff({ role, fullName: role, phone: nextPhone() });
      return (await login(ctx.api, s.phone)).token;
    };
    admin = await mk('ADMIN');
    reception = await mk('RECEPTIONIST');
    branchId = (await ownerQuery<{ id: string }>(`SELECT id FROM branches WHERE code = 'Q1'`))[0].id;
    packageId = (await ownerQuery<{ id: string }>(`SELECT id FROM package_types WHERE code = 'BOOK_1'`))[0]
      .id;
    rewardId = (
      await ownerQuery<{ id: string }>(
        `INSERT INTO rewards (tenant_id, sku, name, marks_cost, stock)
         VALUES ($1, $2, 'Băng đa HVP', 120, 5) RETURNING id`,
        [ctx.tenantId, randomUUID()],
      )
    )[0].id;
  });
  afterEach(() => resetClock());

  it('keeps and spends Marks while frozen, and carries them into the next package', async () => {
    setClock(fixedClock(new Date('2026-11-10T03:00:00Z')));
    const m = await registerMember(ctx.api);
    await ctx.tx(() =>
      ctx.services.points.award({ memberId: m.userId, source: 'OPENING', marks: 300, note: 'Số dư đầu' }),
    );
    await ownerQuery(
      `INSERT INTO memberships (tenant_id, member_id, package_type_id, start_date, end_date)
       VALUES ($1, $2, $3, '2026-10-01', '2026-11-09')`,
      [ctx.tenantId, m.userId, packageId],
    );
    const ledger = async () =>
      (await ownerQuery(`SELECT 1 FROM point_transactions WHERE member_id = $1`, [m.userId])).length;
    const wallet = async () => (await ctx.api.get('/api/v1/me/armory/wallet').set(bearer(m.token))).body.data;
    const redeem = () =>
      ctx.api
        .post('/api/v1/armory/redemptions')
        .set(bearer(m.token))
        .send({ rewardId, pickupBranchId: branchId, idempotencyKey: randomUUID() });

    const run = await ctx.api.post('/api/v1/admin/batch-jobs/expiry/run').set(bearer(admin));
    expect(run.body.data.status).toBe('SUCCESS');
    expect(await wallet()).toMatchObject({
      status: 'FROZEN',
      marksBalance: 300,
      marksAvailable: 300,
      canRedeem: true,
    });
    expect(await ledger()).toBe(1); // freezing posts nothing

    const frozenOrder = await redeem();
    expect(frozenOrder.status).toBe(201);
    expect(frozenOrder.body.data.wallet).toMatchObject({ marksHeld: 120, marksAvailable: 180 });

    const renew = await ctx.api
      .post(`/api/v1/members/${m.userId}/memberships`)
      .set(bearer(reception))
      .send({ packageTypeId: packageId, paymentEvidenceUrl: EVIDENCE });
    expect(renew.body.data).toMatchObject({ mode: 'ACTIVATED', reactivated: true });
    expect(await wallet()).toMatchObject({
      status: 'ACTIVE',
      marksBalance: 300,
      marksHeld: 120,
      canRedeem: true,
    });
    expect((await redeem()).status).toBe(201);
  });

  it('still blocks an INACTIVE account without touching its balance', async () => {
    const m = await registerMember(ctx.api);
    await ctx.tx(() =>
      ctx.services.points.award({ memberId: m.userId, source: 'OPENING', marks: 300, note: 'Số dư đầu' }),
    );
    await ownerQuery(`UPDATE members SET status = 'INACTIVE', status_since = now() WHERE user_id = $1`, [
      m.userId,
    ]);
    await expect(ctx.tx(() => ctx.services.points.assertMarksAvailable(m.userId, 100))).rejects.toMatchObject(
      { code: 'MEMBER_INACTIVE' },
    );
    expect(await ctx.tx(() => ctx.services.points.wallet(m.userId))).toMatchObject({
      marksBalance: 300,
      canRedeem: false,
    });
  });
});
