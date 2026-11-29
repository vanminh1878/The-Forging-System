import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/core/widgets/shimmer_box.dart';
import 'package:hvp_forging/features/auth/presentation/providers/auth_controller.dart';
import 'package:hvp_forging/features/leaderboard/domain/leaderboard.dart';
import 'package:hvp_forging/features/leaderboard/presentation/providers/leaderboard_providers.dart';
import 'package:hvp_forging/features/leaderboard/presentation/screens/leaderboard_screen.dart';

import '../../helpers/test_harness.dart';
import 'fixtures.dart';

Future<void> _pump(WidgetTester tester, FakeLeaderboardRepository repo) =>
    pumpHvp(
      tester,
      const LeaderboardScreen(),
      overrides: [
        leaderboardRepositoryProvider.overrideWithValue(repo),
        currentUserIdProvider.overrideWithValue('member-1'),
      ],
    );

void main() {
  testWidgets('shows a placeholder while loading', (tester) async {
    final pending = Completer<YearlyBoard?>();
    await _pump(
        tester, FakeLeaderboardRepository(onBoard: () => pending.future));
    await tester.pump();
    expect(find.byType(ShimmerList), findsOneWidget);
    pending.complete(board());
    await tester.pumpAndSettle();
  });

  testWidgets('lists places, names and DP and marks my row', (tester) async {
    await _pump(tester, FakeLeaderboardRepository());
    await tester.pumpAndSettle();

    expect(find.text('MÙA 2026'), findsOneWidget);
    expect(find.text('3 học viên có DP trong mùa'), findsOneWidget);
    expect(find.text('TOP 10'), findsOneWidget);
    expect(find.text('NGOÀI TOP 10'), findsNothing);
    expect(find.text('Nguyễn Văn An'), findsOneWidget);
    expect(find.text('5.120'), findsOneWidget);
    expect(find.text('BẠN'), findsOneWidget);
  });

  testWidgets('separates the places after the Top 10', (tester) async {
    await _pump(
      tester,
      FakeLeaderboardRepository(
        onBoard: () async => board(items: <BoardEntry>[
          entry(10, 'Người Hạng Mười', 200),
          entry(11, 'Người Hạng Mười Một', 150),
        ]),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('TOP 10'), findsOneWidget);
    expect(find.text('NGOÀI TOP 10'), findsOneWidget);
  });

  testWidgets('guides the member when nobody has DP yet', (tester) async {
    await _pump(
      tester,
      FakeLeaderboardRepository(
          onBoard: () async => board(items: <BoardEntry>[])),
    );
    await tester.pumpAndSettle();

    expect(find.text('CHƯA AI CÓ DP'), findsOneWidget);
    expect(find.text('XEM LỊCH TẬP'), findsOneWidget);
  });

  testWidgets('explains a year without a season', (tester) async {
    await _pump(tester, FakeLeaderboardRepository(onBoard: () async => null));
    await tester.pumpAndSettle();
    expect(find.text('CHƯA CÓ MÙA GIẢI'), findsOneWidget);
  });

  testWidgets('shows the error and loads again on retry', (tester) async {
    var calls = 0;
    await _pump(
      tester,
      FakeLeaderboardRepository(onBoard: () async {
        if (calls++ == 0) {
          throw const ApiException(code: 'NETWORK_ERROR', message: 'Mất mạng');
        }
        return board();
      }),
    );
    await tester.pumpAndSettle();
    expect(find.text('Mất mạng'), findsOneWidget);

    await tester.tap(find.text('THỬ LẠI'));
    await tester.pumpAndSettle();
    expect(find.text('Nguyễn Văn An'), findsOneWidget);
  });
}
