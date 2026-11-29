-- =====================================================================
-- 0020 - Yearly DP leaderboard: season prizes (LB-04), closing job (LB-05)
--
-- One prize per place group, written by an admin: 1st, 2nd, 3rd and "Top 10"
-- (places 4 to 10). Null means no prize has been announced for that group.
-- The text is copied onto leaderboard_season_winners.prize when the season is
-- closed, so editing a season never changes what a winner was promised.
-- =====================================================================

alter table leaderboard_seasons
  add column prize_top1  text check (char_length(prize_top1) between 1 and 200),
  add column prize_top2  text check (char_length(prize_top2) between 1 and 200),
  add column prize_top3  text check (char_length(prize_top3) between 1 and 200),
  add column prize_top10 text check (char_length(prize_top10) between 1 and 200);

-- batch_runs only accepts known job keys. 'leaderboard-close' is new; 'armory-redemption-expiry'
-- was registered earlier but never listed, so every run of it failed and was rolled back.
alter table batch_runs drop constraint batch_runs_batch_key_check;
alter table batch_runs add constraint batch_runs_batch_key_check check (batch_key in
  ('expiry','reminder','inactive','streak','comeback','challenge','nudge','armory','sessions',
   'streak-weekly-close','armory-redemption-expiry','leaderboard-close'));
