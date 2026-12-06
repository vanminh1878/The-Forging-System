import '../../../core/utils/json_utils.dart';
import '../../leaderboard/data/dto/leaderboard_dto.dart';
import '../../leaderboard/domain/leaderboard.dart';
import '../../leaderboard/domain/season_results.dart';
import '../domain/leaderboard_admin.dart';
import '../domain/leaderboard_admin_repository.dart';
import 'leaderboard_admin_api.dart';

class LeaderboardAdminRepositoryImpl implements LeaderboardAdminRepository {
  LeaderboardAdminRepositoryImpl(this._api);

  final LeaderboardAdminApi _api;

  @override
  Future<List<AdminSeason>> seasons() async {
    final response = await _api.seasons();
    return response.dataList
        .map((item) => _season(asMap(item)))
        .toList(growable: false);
  }

  @override
  Future<void> savePrizes(int year, SeasonPrizes prizes, String reason) =>
      // All four keys are sent: null withdraws an announced prize.
      _api.savePrizes(year, <String, dynamic>{
        'prizes': <String, dynamic>{
          'top1': prizes.top1,
          'top2': prizes.top2,
          'top3': prizes.top3,
          'top10': prizes.top10,
        },
        'reason': reason.trim(),
      });

  @override
  Future<AdminSeasonWinners> winners(int year) async {
    final data = (await _api.winners(year)).dataMap;
    return AdminSeasonWinners(
      season: _season(asMap(data['season'])),
      items: asList(data['items'])
          .map((item) => _winner(asMap(item)))
          .toList(growable: false),
    );
  }

  @override
  Future<void> award(String winnerId, String note) =>
      _api.award(winnerId, note.trim());

  AdminSeason _season(JsonMap json) => AdminSeason(
        year: intOf(json, 'year'),
        status: seasonStatusFrom(str(json, 'status')),
        prizes: seasonPrizesFromJson(asMap(json['prizes'])),
        winnersCount: intOf(json, 'winnersCount'),
        pendingCount: intOf(json, 'pendingCount'),
      );

  AdminWinner _winner(JsonMap json) => AdminWinner(
        id: str(json, 'id'),
        fullName: str(json, 'fullName'),
        position: intOf(json, 'position'),
        dpTotal: intOf(json, 'dpTotal'),
        status: prizeStatusFrom(str(json, 'prizeStatus')),
        phone: strOrNull(json, 'phone'),
        prize: strOrNull(json, 'prize'),
        awardedAt: dateOrNull(json, 'awardedAt'),
        awardedByName: strOrNull(json, 'awardedByName'),
        note: strOrNull(json, 'note'),
      );
}
