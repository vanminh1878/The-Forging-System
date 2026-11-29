import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/features/leaderboard/domain/leaderboard.dart';
import 'package:hvp_forging/features/leaderboard/domain/leaderboard_rules.dart';
import 'package:hvp_forging/features/leaderboard/domain/season_results.dart';

import 'fixtures.dart';

/// A season with ten winners: places 1-9 and a last one on [cutoff] DP.
List<BoardEntry> _winners(int cutoff) => <BoardEntry>[
      for (var place = 1; place < 10; place++)
        entry(place, 'P$place', cutoff + (10 - place) * 100),
      entry(10, 'P10', cutoff),
    ];

void main() {
  test('prizeGroups lists the four groups in order', () {
    final groups = prizeGroups(const SeasonPrizes(top1: 'A', top10: 'D'));
    expect(groups, <(String, String?)>[
      ('Hạng 1', 'A'),
      ('Hạng 2', null),
      ('Hạng 3', null),
      ('Hạng 4 – 10', 'D'),
    ]);
  });

  test('closedSeasons keeps closed seasons, newest first', () {
    final closed = closedSeasons(<SeasonSummary>[
      season(2024, status: SeasonStatus.closed),
      season(2026),
      season(2025, status: SeasonStatus.closed),
    ]);
    expect(closed.map((s) => s.year), <int>[2025, 2024]);
  });

  group('dpToPrizePlace', () {
    test('is the gap to the DP of the last prize place', () {
      final value = board(
        items: _winners(500),
        totalRanked: 30,
        me: const MyPlace(position: 14, dpTotal: 320),
      );
      expect(dpToPrizePlace(value), 180);
    });

    test('needs the whole cutoff from a member without DP', () {
      expect(dpToPrizePlace(board(items: _winners(500), totalRanked: 10)), 500);
    });

    test('is nothing for a member already on a prize place, tenth included',
        () {
      for (final place in <int>[1, 10]) {
        final value = board(
          items: _winners(500),
          totalRanked: 30,
          me: MyPlace(position: place, dpTotal: 500),
        );
        expect(dpToPrizePlace(value), isNull);
      }
    });

    test('is any DP while fewer than ten members are ranked', () {
      expect(dpToPrizePlace(board(totalRanked: 3)), 1);
    });

    test('is nothing once the season is closed', () {
      final value = board(
        items: _winners(500),
        totalRanked: 30,
        status: SeasonStatus.closed,
      );
      expect(dpToPrizePlace(value), isNull);
    });
  });
}
