import 'package:hvp_forging/features/leaderboard/domain/leaderboard.dart';
import 'package:hvp_forging/features/leaderboard/domain/leaderboard_repository.dart';

class FakeLeaderboardRepository implements LeaderboardRepository {
  FakeLeaderboardRepository({this.onBoard});

  Future<YearlyBoard?> Function()? onBoard;

  @override
  Future<YearlyBoard?> currentBoard() =>
      onBoard?.call() ?? Future<YearlyBoard?>.value(board());
}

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
