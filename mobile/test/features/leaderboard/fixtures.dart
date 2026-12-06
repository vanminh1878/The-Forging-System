import 'package:hvp_forging/features/leaderboard/domain/leaderboard.dart';
import 'package:hvp_forging/features/leaderboard/domain/leaderboard_repository.dart';
import 'package:hvp_forging/features/leaderboard/domain/season_results.dart';

class FakeLeaderboardRepository implements LeaderboardRepository {
  FakeLeaderboardRepository({this.onBoard, this.onSeasons, this.onResults});

  Future<YearlyBoard?> Function()? onBoard;
  Future<List<SeasonSummary>> Function()? onSeasons;
  Future<SeasonResults> Function(int year)? onResults;

  @override
  Future<YearlyBoard?> currentBoard() =>
      onBoard?.call() ?? Future<YearlyBoard?>.value(board());

  @override
  Future<List<SeasonSummary>> seasons() =>
      onSeasons?.call() ??
      Future<List<SeasonSummary>>.value(<SeasonSummary>[season(2026)]);

  @override
  Future<SeasonResults> results(int year) =>
      onResults?.call(year) ?? Future<SeasonResults>.value(seasonResults(year));
}

SeasonSummary season(
  int year, {
  SeasonStatus status = SeasonStatus.active,
  SeasonPrizes prizes = const SeasonPrizes(top1: 'Găng tay Rival'),
}) =>
    SeasonSummary(year: year, status: status, prizes: prizes);

SeasonResults seasonResults(
  int year, {
  List<SeasonWinner>? items,
  MyPrize? me,
}) =>
    SeasonResults(
      season: season(year, status: SeasonStatus.closed),
      items: items ??
          <SeasonWinner>[
            SeasonWinner(
              position: 1,
              memberId: 'w-$year',
              fullName: 'Quán Quân $year',
              dpTotal: 6000,
              prize: 'Găng tay Rival',
            ),
          ],
      me: me,
    );

BoardEntry entry(
  int position,
  String name,
  int dp, {
  bool isMe = false,
  String? rank = 'THE FORGED',
}) =>
    BoardEntry(
      position: position,
      memberId: 'm-$name',
      fullName: name,
      dpTotal: dp,
      rankName: rank,
      isMe: isMe,
    );

YearlyBoard board({
  List<BoardEntry>? items,
  MyPlace? me,
  int? totalRanked,
  SeasonStatus status = SeasonStatus.active,
}) {
  final rows = items ??
      <BoardEntry>[
        entry(1, 'Nguyễn Văn An', 5120),
        entry(2, 'Trần Thị Bình', 4300, isMe: true),
        entry(2, 'Lê Văn Cường', 4300),
      ];
  return YearlyBoard(
    year: 2026,
    status: status,
    totalRanked: totalRanked ?? rows.length,
    items: rows,
    me: me,
  );
}
