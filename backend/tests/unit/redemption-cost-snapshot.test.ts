import { afterEach, describe, expect, it, vi } from 'vitest';
import { db } from '../../src/db/database';
import { sql } from '../../src/db/sql';
import { RedemptionRepository } from '../../src/modules/armory/redemption.repository';

describe('redemption cost snapshot', () => {
  afterEach(() => vi.restoreAllMocks());

  it('reads tenant reward cost on creation, never overwrites it on transition', async () => {
    vi.spyOn(db, 'currentTenantId').mockReturnValue('tenant');
    const one = vi.spyOn(sql, 'one').mockResolvedValue({});
    const repository = new RedemptionRepository();
    await repository.create({
      id: 'id', code: 'code', memberId: 'member', rewardId: 'reward',
      pickupBranchId: 'branch', marksCost: 200, key: 'key', at: new Date(),
    });
    expect(one.mock.calls[0][0]).toContain('cost_vnd_snapshot');
    expect(one.mock.calls[0][0]).toContain('SELECT cost_vnd FROM rewards WHERE id=$5 AND tenant_id=$2');
    await repository.transition('id', 'DELIVERED', 'actor', null, null);
    expect(one.mock.calls[1][0]).not.toContain('cost_vnd_snapshot');
  });
});
