import 'leaderboard.dart';

/// The prizes of a season; null while none is announced.
class SeasonPrizes {
  const SeasonPrizes({this.top1, this.top2, this.top3, this.top10});

  final String? top1;
  final String? top2;
  final String? top3;

  /// Shared by places 4 to 10, one prize each.
  final String? top10;

  bool get isEmpty =>
      top1 == null && top2 == null && top3 == null && top10 == null;
}

class SeasonSummary {
  const SeasonSummary({
    required this.year,
    required this.status,
    this.prizes = const SeasonPrizes(),
  });

  final int year;
  final SeasonStatus status;
  final SeasonPrizes prizes;
}

enum PrizeStatus { pending, awarded, cancelled }

PrizeStatus prizeStatusFrom(String raw) => switch (raw) {
      'AWARDED' => PrizeStatus.awarded,
      'CANCELLED' => PrizeStatus.cancelled,
      _ => PrizeStatus.pending,
    };

/// A winner stored when the season was closed.
class SeasonWinner {
  const SeasonWinner({
    required this.position,
    required this.memberId,
    required this.fullName,
    required this.dpTotal,
    this.avatarUrl,
    this.prize,
    this.isMe = false,
  });

  final int position;
  final String memberId;
  final String fullName;
  final int dpTotal;
  final String? avatarUrl;
  final String? prize;
  final bool isMe;
}

/// The viewer's own prize of a closed season.
class MyPrize {
  const MyPrize({
    required this.position,
    required this.dpTotal,
    required this.status,
    this.prize,
  });

  final int position;
  final int dpTotal;
  final PrizeStatus status;
  final String? prize;
}

class SeasonResults {
  const SeasonResults({required this.season, required this.items, this.me});

  final SeasonSummary season;
  final List<SeasonWinner> items;

  /// Null for staff and for a member who did not win.
  final MyPrize? me;
}
