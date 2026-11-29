import '../../../../core/utils/json_utils.dart';
import '../../domain/leaderboard.dart';
import '../../domain/season_results.dart';

YearlyBoard yearlyBoardFromJson(JsonMap json) {
  final season = asMap(json['season']);
  final me = json['me'];
  return YearlyBoard(
    year: intOf(season, 'year'),
    status: seasonStatusFrom(str(season, 'status')),
    totalRanked: intOf(json, 'totalRanked'),
    items: asList(json['items'])
        .map((item) => boardEntryFromJson(asMap(item)))
        .toList(growable: false),
    me: me == null ? null : myPlaceFromJson(asMap(me)),
  );
}

BoardEntry boardEntryFromJson(JsonMap json) {
  final rank = json['rank'];
  return BoardEntry(
    position: intOf(json, 'position'),
    memberId: str(json, 'memberId'),
    fullName: str(json, 'fullName'),
    dpTotal: intOf(json, 'dpTotal'),
    avatarUrl: strOrNull(json, 'avatarUrl'),
    rankName: rank == null ? null : strOrNull(asMap(rank), 'name'),
    isMe: boolOf(json, 'isMe'),
  );
}

SeasonPrizes seasonPrizesFromJson(JsonMap json) => SeasonPrizes(
      top1: strOrNull(json, 'top1'),
      top2: strOrNull(json, 'top2'),
      top3: strOrNull(json, 'top3'),
      top10: strOrNull(json, 'top10'),
    );

SeasonSummary seasonSummaryFromJson(JsonMap json) => SeasonSummary(
      year: intOf(json, 'year'),
      status: seasonStatusFrom(str(json, 'status')),
      prizes: seasonPrizesFromJson(asMap(json['prizes'])),
    );

SeasonResults seasonResultsFromJson(JsonMap json) {
  final me = json['me'];
  return SeasonResults(
    season: seasonSummaryFromJson(asMap(json['season'])),
    items: asList(json['items']).map((item) {
      final winner = asMap(item);
      return SeasonWinner(
        position: intOf(winner, 'position'),
        memberId: str(winner, 'memberId'),
        fullName: str(winner, 'fullName'),
        dpTotal: intOf(winner, 'dpTotal'),
        avatarUrl: strOrNull(winner, 'avatarUrl'),
        prize: strOrNull(winner, 'prize'),
        isMe: boolOf(winner, 'isMe'),
      );
    }).toList(growable: false),
    me: me == null ? null : myPrizeFromJson(asMap(me)),
  );
}

MyPrize myPrizeFromJson(JsonMap json) => MyPrize(
      position: intOf(json, 'position'),
      dpTotal: intOf(json, 'dpTotal'),
      prize: strOrNull(json, 'prize'),
      status: prizeStatusFrom(str(json, 'prizeStatus')),
    );

MyPlace myPlaceFromJson(JsonMap json) => MyPlace(
      position: intOf(json, 'position'),
      dpTotal: intOf(json, 'dpTotal'),
    );
