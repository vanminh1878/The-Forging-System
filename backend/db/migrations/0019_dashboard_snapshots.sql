-- Unknown historical costs and completion times remain NULL; never backfill estimates.
ALTER TABLE redemptions ADD COLUMN cost_vnd_snapshot integer CHECK (cost_vnd_snapshot >= 0);
ALTER TABLE memberships ADD COLUMN completed_at timestamptz;
