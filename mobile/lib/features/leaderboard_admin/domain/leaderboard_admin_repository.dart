import '../../leaderboard/domain/season_results.dart';
import 'leaderboard_admin.dart';

abstract interface class LeaderboardAdminRepository {
  /// Every season, newest first.
  Future<List<AdminSeason>> seasons();

  /// Sets the prizes of a season, creating this year's or next year's season.
  Future<void> savePrizes(int year, SeasonPrizes prizes, String reason);

  Future<AdminSeasonWinners> winners(int year);

  /// Records that a prize was handed over. It cannot be undone.
  Future<void> award(String winnerId, String note);
}
