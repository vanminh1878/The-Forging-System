import { afterEach, describe, expect, it, vi } from 'vitest';
import { sql } from '../../src/db/sql';
import { DashboardRepository } from '../../src/modules/dashboard/dashboard.repository';

describe('dashboard risk pagination', () => {
  afterEach(() => vi.restoreAllMocks());

  it('uses the same branch and search scope for rows and total', async () => {
    const many = vi.spyOn(sql, 'many').mockResolvedValue([]);
    const scalar = vi.spyOn(sql, 'scalar').mockResolvedValue(42);
    const now = new Date('2026-12-02T03:00:00Z');
    const result = await new DashboardRepository().riskMembersPage(
      { from: now, to: now, weekFrom: now, now, branchId: null, branchIds: ['one', 'two'] },
      ' An ', 20, 20,
    );
    expect(many.mock.calls[0][1]).toEqual([now, ['one', 'two'], 'An', 20, 20]);
    expect(scalar.mock.calls[0][1]).toEqual([now, ['one', 'two'], 'An']);
    expect(result).toEqual({ items: [], total: 42 });
  });
});
