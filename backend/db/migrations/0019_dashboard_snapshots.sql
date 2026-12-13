-- Unknown historical costs and completion times remain NULL; never backfill estimates.
ALTER TABLE redemptions ADD COLUMN IF NOT EXISTS cost_vnd_snapshot integer CHECK (cost_vnd_snapshot >= 0);
-- Some installations already applied 0021, which created a non-null default.
-- Historical orders with no known snapshot must remain distinguishable.
ALTER TABLE redemptions ALTER COLUMN cost_vnd_snapshot DROP NOT NULL;
ALTER TABLE redemptions ALTER COLUMN cost_vnd_snapshot DROP DEFAULT;
ALTER TABLE memberships ADD COLUMN completed_at timestamptz;
