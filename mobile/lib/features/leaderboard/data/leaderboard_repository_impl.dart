import '../../../core/error/api_exception.dart';
import '../domain/leaderboard.dart';
import '../domain/leaderboard_repository.dart';
import '../domain/leaderboard_rules.dart';
import 'dto/leaderboard_dto.dart';
import 'leaderboard_api.dart';

class LeaderboardRepositoryImpl implements LeaderboardRepository {
  LeaderboardRepositoryImpl(this._api);

  final LeaderboardApi _api;

  static const String _noSeason = 'LEADERBOARD_SEASON_NOT_FOUND';

  @override
  Future<YearlyBoard?> currentBoard() async {
    try {
      final response = await _api.board(top: boardSize);
      return yearlyBoardFromJson(response.dataMap);
    } on ApiException catch (e) {
      if (e.code == _noSeason) return null;
      rethrow;
    }
  }
}
