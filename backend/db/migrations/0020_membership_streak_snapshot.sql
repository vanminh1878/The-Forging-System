-- Only captured when completion happens in the current transaction. Historical
-- memberships and date expiry without an exact snapshot remain unknown.
ALTER TABLE memberships ADD COLUMN streak_weeks_at_completion integer
  CHECK (streak_weeks_at_completion >= 0);
