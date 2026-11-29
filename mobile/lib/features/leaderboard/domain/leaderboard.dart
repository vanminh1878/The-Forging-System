/// Entities of the yearly DP leaderboard ("THE BOARD").
enum SeasonStatus { upcoming, active, closed }

SeasonStatus seasonStatusFrom(String raw) => switch (raw) {
      'CLOSED' => SeasonStatus.closed,
      'UPCOMING' => SeasonStatus.upcoming,
      _ => SeasonStatus.active,
    };

class BoardEntry {
  const BoardEntry({
    required this.position,
    required this.memberId,
    required this.fullName,
    required this.dpTotal,
    this.avatarUrl,
    this.rankName,
    this.isMe = false,
  });

  /// Shared by members tied on DP, so several rows can carry the same place.
  final int position;
  final String memberId;
  final String fullName;
  final int dpTotal;
  final String? avatarUrl;
  final String? rankName;
  final bool isMe;
}

/// The viewer's own place, also when it is below the rows that were loaded.
class MyPlace {
  const MyPlace({required this.position, required this.dpTotal});

  final int position;
  final int dpTotal;
}

class YearlyBoard {
  const YearlyBoard({
    required this.year,
    required this.status,
    required this.totalRanked,
    required this.items,
    this.me,
  });

  final int year;
  final SeasonStatus status;

  /// Members with DP this season: the whole board, not only [items].
  final int totalRanked;
  final List<BoardEntry> items;

  /// Null for staff and for a member without DP this season.
  final MyPlace? me;
}
