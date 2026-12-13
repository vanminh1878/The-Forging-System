-- =====================================================================
-- 0021 - Gift cost price (spec v1.0, Armory)
--   * rewards.cost_vnd: cost price of a gift, visible to admins only.
--   * redemptions.cost_vnd_snapshot is created by 0019 on fresh installations;
--     the application records the price when the order is placed.
-- Both were removed in 0001 while the admin armory and dashboard still use
-- them. Existing installations may already contain zero-valued snapshots;
-- their original historical cost cannot be inferred.
-- IF NOT EXISTS keeps a column that was added by hand.
-- =====================================================================

alter table rewards
  add column if not exists cost_vnd int not null default 0 check (cost_vnd >= 0);

alter table redemptions
  add column if not exists cost_vnd_snapshot int not null default 0 check (cost_vnd_snapshot >= 0);
