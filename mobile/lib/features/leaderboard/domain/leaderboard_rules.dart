import 'leaderboard.dart';

/// Places that win a prize when a season closes.
const int prizePlaces = 10;

/// Places asked from the server: the winners and the chasing pack (the API allows 50).
const int boardSize = 50;

/// DP the viewer still needs to reach a prize place. A tie on the last place
/// wins, so matching its DP is enough. Null when the viewer is already there or
/// the season is closed.
int? dpToPrizePlace(YearlyBoard board) {
  if (board.status == SeasonStatus.closed) return null;
  final me = board.me;
  if (me != null && me.position <= prizePlaces) return null;
  // With places to spare, any DP wins one.
  if (board.totalRanked < prizePlaces) return me == null ? 1 : null;
  final winners = board.items.where((e) => e.position <= prizePlaces);
  if (winners.isEmpty) return null;
  final cutoff = winners.map((e) => e.dpTotal).reduce((a, b) => a < b ? a : b);
  return cutoff - (me?.dpTotal ?? 0);
}
