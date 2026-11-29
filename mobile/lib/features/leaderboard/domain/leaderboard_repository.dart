import 'leaderboard.dart';

abstract interface class LeaderboardRepository {
  /// The board of the season in progress; null while this year has no season.
  Future<YearlyBoard?> currentBoard();
}
