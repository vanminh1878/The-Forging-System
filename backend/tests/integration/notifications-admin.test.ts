import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { bearer, bootTestApp, createStaff, login, ownerQuery, registerMember } from '../helpers/test-app';
import type { TestContext } from '../helpers/test-app';

/** Contract the admin screens rely on (NTF-10, NTF-11, NTF-12). */
describe('admin notification templates and broadcast', () => {
  let ctx: TestContext;
  let admin: string;
  let outsiders: string[];
  let member: { token: string; userId: string };

  const templates = (token: string) =>
    ctx.api.get('/api/v1/admin/notifications/templates').set(bearer(token));
  const put = (token: string, event: string, body: object) =>
    ctx.api.put(`/api/v1/admin/notifications/templates/${event}`).set(bearer(token)).send(body);
  const broadcast = (token: string, body: object) =>
    ctx.api.post('/api/v1/admin/notifications/broadcast').set(bearer(token)).send(body);

  const edit = { title: 'Xong buổi tập', body: 'Bạn được +{dp} DP.', isEnabled: true };
  const message = { scope: 'all', title: 'Nghỉ lễ', body: 'Mai phòng tập nghỉ.' };

  // Templates survive the data reset between files (the seed keeps existing rows), so this file starts
  // from the seeded copy and leaves nothing edited behind.
  const dropTemplates = () => ownerQuery('DELETE FROM notification_templates');

  afterAll(dropTemplates);

  beforeAll(async () => {
    await dropTemplates();
    ctx = await bootTestApp();
    member = await registerMember(ctx.api);
    const adminUser = await createStaff({ role: 'ADMIN', fullName: 'Quản Trị', phone: '0900000901' });
    admin = (await login(ctx.api, adminUser.phone)).token;
    const coach = await createStaff({ role: 'COACH', fullName: 'Huấn Luyện', phone: '0900000902' });
    const reception = await createStaff({ role: 'RECEPTIONIST', fullName: 'Lễ Tân', phone: '0900000903' });
    outsiders = [
      member.token,
      (await login(ctx.api, coach.phone)).token,
      (await login(ctx.api, reception.phone)).token,
    ];
  });

  it('lists the seeded templates with the fields the app reads', async () => {
    const res = await templates(admin);
    expect(res.status).toBe(200);
    expect(res.body.data).toHaveLength(10);
    expect(res.body.data).toContainEqual(
      expect.objectContaining({
        eventType: 'SESSION_COMPLETED',
        title: expect.any(String),
        body: expect.any(String),
        isEnabled: true,
      }),
    );
  });

  it('saves a trimmed template and lists it back', async () => {
    const res = await put(admin, 'SESSION_COMPLETED', {
      ...edit,
      title: '  Xong buổi tập  ',
      isEnabled: false,
    });
    expect(res.status).toBe(204);
    const saved = (await templates(admin)).body.data.find(
      (t: { eventType: string }) => t.eventType === 'SESSION_COMPLETED',
    );
    expect(saved).toMatchObject({ title: 'Xong buổi tập', body: 'Bạn được +{dp} DP.', isEnabled: false });
  });

  it('rejects lengths outside the limits and an unknown event', async () => {
    for (const body of [
      { ...edit, title: ' a ' },
      { ...edit, title: 'a'.repeat(121) },
      { ...edit, body: 'a' },
      { ...edit, body: 'a'.repeat(1001) },
      { title: 'Ab', body: 'Cd' },
    ]) {
      expect((await put(admin, 'RANK_EARNED', body)).status).toBe(400);
    }
    expect(
      (await put(admin, 'RANK_EARNED', { ...edit, title: 'a'.repeat(120), body: 'a'.repeat(1000) })).status,
    ).toBe(204);
    expect((await put(admin, 'NO_SUCH_EVENT', edit)).status).toBe(404);
  });

  it('sends a broadcast that the member reads, and audits it', async () => {
    const res = await broadcast(admin, message);
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({ id: expect.any(String), audienceCount: 1 });

    const inbox = await ctx.api.get('/api/v1/me/notifications?limit=50').set(bearer(member.token));
    expect(inbox.body.data.map((n: { title: string }) => n.title)).toContain('Nghỉ lễ');
    const audits = await ownerQuery(
      `SELECT 1 FROM audit_logs WHERE action = 'NOTIFICATION_BROADCAST' AND entity_id = $1`,
      [res.body.data.id],
    );
    expect(audits).toHaveLength(1);
  });

  it('requires the id that matches the scope, and valid lengths', async () => {
    for (const body of [
      { ...message, scope: 'branch' },
      { ...message, scope: 'rank' },
      { ...message, scope: 'everyone' },
      { ...message, title: 'a' },
      { ...message, body: 'a'.repeat(1001) },
    ]) {
      expect((await broadcast(admin, body)).status).toBe(400);
    }
  });

  it('counts only the learners of the chosen branch', async () => {
    const branches = await ownerQuery<{ id: string }>(`SELECT id FROM branches ORDER BY code`);
    await ownerQuery(`UPDATE members SET home_branch_id = $2 WHERE user_id = $1`, [
      member.userId,
      branches[0].id,
    ]);
    const mine = await broadcast(admin, { ...message, scope: 'branch', branchId: branches[0].id });
    const other = await broadcast(admin, { ...message, scope: 'branch', branchId: branches[1].id });
    expect(mine.body.data.audienceCount).toBe(1);
    expect(other.body.data.audienceCount).toBe(0);
  });

  it('is closed to every other role and to signed-out callers', async () => {
    for (const token of outsiders) {
      expect((await templates(token)).status).toBe(403);
      expect((await put(token, 'RANK_EARNED', edit)).status).toBe(403);
      expect((await broadcast(token, message)).status).toBe(403);
    }
    expect((await ctx.api.get('/api/v1/admin/notifications/templates')).status).toBe(401);
  });
});
