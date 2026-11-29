import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { bootTestApp, ownerQuery } from '../helpers/test-app';
import type { TestContext } from '../helpers/test-app';

const KEY = 'points.completion_threshold';

describe('settings cache lives only as long as its transaction', () => {
  let ctx: TestContext;
  let otherTenant: string;

  beforeAll(async () => {
    ctx = await bootTestApp();
    otherTenant = (
      await ownerQuery<{ id: string }>(
        `INSERT INTO tenants (code, name) VALUES ('cache-test', 'Cache test') RETURNING id`,
      )
    )[0].id;
  });
  afterAll(async () => {
    await ownerQuery(`DELETE FROM system_configs`);
    await ownerQuery(`DELETE FROM tenants WHERE id = $1`, [otherTenant]);
  });

  /** Reads on many pooled connections at once: each transaction stays open while the others read. */
  async function readEverywhere(tenantId = ctx.tenantId): Promise<number[]> {
    const { db } = await import('../../src/db/database');
    return Promise.all(
      Array.from({ length: 10 }, () =>
        db.tenantTx(tenantId, async () => {
          const value = await ctx.services.settings.getNumber(KEY);
          await db.current().query('SELECT pg_sleep(0.05)');
          return value;
        }),
      ),
    );
  }

  it('every connection sees a change, and no tenant reads another one', async () => {
    expect(new Set(await readEverywhere())).toEqual(new Set([70]));
    await ctx.tx(() => ctx.services.settings.set(KEY, 85, null, 'test'));
    expect(new Set(await readEverywhere())).toEqual(new Set([85]));
    expect(new Set(await readEverywhere(otherTenant))).toEqual(new Set([70]));
  });

  it('reads its own write inside one transaction', async () => {
    const seen = await ctx.tx(async () => {
      const before = await ctx.services.settings.getNumber(KEY);
      await ctx.services.settings.set(KEY, before - 1, null, 'test');
      return [before, await ctx.services.settings.getNumber(KEY)];
    });
    expect(seen[1]).toBe(seen[0] - 1);
  });
});
