import 'leaderboard.dart';
import 'season_results.dart';

abstract interface class LeaderboardRepository {
  /// The board of the season in progress; null while this year has no season.
  Future<YearlyBoard?> currentBoard();

  /// Seasons in progress and closed ones, newest first.
  Future<List<SeasonSummary>> seasons();

  /// Prizes and stored winners of a season; no winners until it is closed.
  Future<SeasonResults> results(int year);
}
