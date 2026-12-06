import '../../leaderboard/domain/leaderboard.dart';
import '../../leaderboard/domain/season_results.dart';

/// A season as the admin sees it, with how many prizes are still to be handed
/// over.
class AdminSeason {
  const AdminSeason({
    required this.year,
    required this.status,
    this.prizes = const SeasonPrizes(),
    this.winnersCount = 0,
    this.pendingCount = 0,
  });

  final int year;
  final SeasonStatus status;
  final SeasonPrizes prizes;
  final int winnersCount;
  final int pendingCount;
}

/// A stored winner with the contact and handover details only admins see.
class AdminWinner {
  const AdminWinner({
    required this.id,
    required this.fullName,
    required this.position,
    required this.dpTotal,
    required this.status,
    this.phone,
    this.prize,
    this.awardedAt,
    this.awardedByName,
    this.note,
  });

  final String id;
  final String fullName;
  final int position;
  final int dpTotal;
  final PrizeStatus status;
  final String? phone;
  final String? prize;
  final DateTime? awardedAt;
  final String? awardedByName;
  final String? note;
}

class AdminSeasonWinners {
  const AdminSeasonWinners({required this.season, required this.items});

  final AdminSeason season;
  final List<AdminWinner> items;
}
