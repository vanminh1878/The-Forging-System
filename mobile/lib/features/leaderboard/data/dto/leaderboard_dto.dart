import '../../../../core/utils/json_utils.dart';
import '../../domain/leaderboard.dart';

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

MyPlace myPlaceFromJson(JsonMap json) => MyPlace(
      position: intOf(json, 'position'),
      dpTotal: intOf(json, 'dpTotal'),
    );
