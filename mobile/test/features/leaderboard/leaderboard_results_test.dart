import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/app/route_paths.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/features/auth/presentation/providers/auth_controller.dart';
import 'package:hvp_forging/features/leaderboard/domain/leaderboard.dart';
import 'package:hvp_forging/features/leaderboard/domain/season_results.dart';
import 'package:hvp_forging/features/leaderboard/presentation/providers/leaderboard_providers.dart';
import 'package:hvp_forging/features/leaderboard/presentation/screens/leaderboard_screen.dart';
import 'package:hvp_forging/features/notifications/presentation/notification_target.dart';

import '../../helpers/test_harness.dart';
import 'fixtures.dart';

Future<void> _pump(
  WidgetTester tester,
  FakeLeaderboardRepository repo, {
  bool showResults = true,
}) async {
  await pumpHvp(
    tester,
    LeaderboardScreen(showResults: showResults),
    overrides: [
      leaderboardRepositoryProvider.overrideWithValue(repo),
      currentUserIdProvider.overrideWithValue('member-1'),
    ],
  );
  await tester.pumpAndSettle();
}

List<SeasonSummary> _seasons() => <SeasonSummary>[
      season(2027),
      season(2026, status: SeasonStatus.closed),
      season(2025, status: SeasonStatus.closed),
    ];

void main() {
  testWidgets('shows the newest closed season with prizes and winners',
      (tester) async {
    await _pump(
      tester,
      FakeLeaderboardRepository(onSeasons: () async => _seasons()),
    );

    expect(find.text('PHẦN THƯỞNG MÙA 2026'), findsOneWidget);
    expect(find.text('Chưa công bố'), findsNWidgets(3));
    expect(find.text('Quán Quân 2026'), findsOneWidget);
    expect(find.text('KẾT QUẢ CỦA TÔI'), findsNothing);
  });

  testWidgets('switches to an older season', (tester) async {
    await _pump(
      tester,
      FakeLeaderboardRepository(onSeasons: () async => _seasons()),
    );

    await tester.tap(find.text('Mùa 2025'));
    await tester.pumpAndSettle();

    expect(find.text('Quán Quân 2025'), findsOneWidget);
    expect(find.text('Quán Quân 2026'), findsNothing);
  });

  testWidgets('shows a winner their place, prize and handover status',
      (tester) async {
    await _pump(
      tester,
      FakeLeaderboardRepository(
        onSeasons: () async => _seasons(),
        onResults: (year) async => seasonResults(
          year,
          me: const MyPrize(
            position: 5,
            dpTotal: 2100,
            status: PrizeStatus.pending,
          ),
        ),
      ),
    );

    expect(find.text('#5'), findsOneWidget);
    expect(find.text('Phần thưởng: sẽ được thông báo sau'), findsOneWidget);
    expect(find.text('CHỜ TRAO'), findsOneWidget);
  });

  testWidgets(
      'explains that no season is closed yet and goes back to the board',
      (tester) async {
    await _pump(tester, FakeLeaderboardRepository());

    expect(find.text('CHƯA CÓ MÙA GIẢI KẾT THÚC'), findsOneWidget);
    await tester.tap(find.text('XEM MÙA NÀY'));
    await tester.pumpAndSettle();
    expect(find.text('MÙA 2026'), findsOneWidget);
  });

  testWidgets('explains a closed season without winners', (tester) async {
    await _pump(
      tester,
      FakeLeaderboardRepository(
        onSeasons: () async => _seasons(),
        onResults: (year) async => seasonResults(year, items: <SeasonWinner>[]),
      ),
    );
    expect(find.text('KHÔNG CÓ NGƯỜI TRÚNG THƯỞNG'), findsOneWidget);
  });

  testWidgets('shows the error of the results with a retry', (tester) async {
    await _pump(
      tester,
      FakeLeaderboardRepository(
        onSeasons: () async => _seasons(),
        onResults: (_) async => throw const ApiException(
            code: 'NETWORK_ERROR', message: 'Mất mạng'),
      ),
    );
    expect(find.text('Mất mạng'), findsOneWidget);
    expect(find.text('THỬ LẠI'), findsOneWidget);
  });

  testWidgets('shows the prizes at stake on the board tab', (tester) async {
    await _pump(tester, FakeLeaderboardRepository(), showResults: false);

    expect(find.text('PHẦN THƯỞNG MÙA 2026'), findsOneWidget);
    expect(find.text('Găng tay Rival'), findsOneWidget);
  });

  testWidgets('keeps the board when the prizes cannot be loaded',
      (tester) async {
    await _pump(
      tester,
      FakeLeaderboardRepository(
        onSeasons: () async => throw const ApiException(
            code: 'NETWORK_ERROR', message: 'Mất mạng'),
      ),
      showResults: false,
    );

    expect(find.text('Không tải được phần thưởng.'), findsOneWidget);
    expect(find.text('Nguyễn Văn An'), findsOneWidget);
  });

  test('a Top 10 notification opens the results tab', () {
    expect(
      notificationTarget('LEADERBOARD_TOP')?.path,
      StudentPaths.leaderboardResults,
    );
    expect(Uri.parse(StudentPaths.leaderboardResults).queryParameters, {
      'tab': 'results',
    });
  });
}
