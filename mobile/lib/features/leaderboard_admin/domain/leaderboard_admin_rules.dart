import '../../leaderboard/domain/season_results.dart';
import 'leaderboard_admin.dart';

/// Longest prize text the server accepts.
const int prizeMaxLength = 200;

/// A blank field means the prize is not announced yet.
String? normalizePrize(String input) {
  final text = input.trim();
  return text.isEmpty ? null : text;
}

SeasonPrizes prizesFromInput({
  required String top1,
  required String top2,
  required String top3,
  required String top10,
}) =>
    SeasonPrizes(
      top1: normalizePrize(top1),
      top2: normalizePrize(top2),
      top3: normalizePrize(top3),
      top10: normalizePrize(top10),
    );

bool samePrizes(SeasonPrizes a, SeasonPrizes b) =>
    a.top1 == b.top1 &&
    a.top2 == b.top2 &&
    a.top3 == b.top3 &&
    a.top10 == b.top10;

/// Seasons the admin may still create: this year and the next one, when missing.
List<int> creatableYears(List<AdminSeason> seasons, int currentYear) =>
    <int>[currentYear, currentYear + 1]
        .where((year) => seasons.every((s) => s.year != year))
        .toList(growable: false);

/// How many of the four place groups have a prize.
int announcedPrizes(SeasonPrizes prizes) => <String?>[
      prizes.top1,
      prizes.top2,
      prizes.top3,
      prizes.top10,
    ].where((prize) => prize != null).length;
