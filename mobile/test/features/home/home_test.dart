import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/core/config/app_config.dart';
import 'package:hvp_forging/core/network/api_client.dart';
import 'package:hvp_forging/core/network/dio_factory.dart';
import 'package:hvp_forging/core/storage/token_store.dart';
import 'package:hvp_forging/features/home/data/home_repository_impl.dart';
import 'package:hvp_forging/features/home/domain/home_summary.dart';
import 'package:hvp_forging/features/home/presentation/home_providers.dart';
import 'package:hvp_forging/features/home/presentation/student_home_screen.dart';

import '../../helpers/scripted_adapter.dart';
import '../../helpers/test_harness.dart';

class _HomeRepo implements HomeRepository {
  @override
  Future<HomeSummary> summary() async => HomeSummary(
        fullName: 'An Võ',
        dpBalance: 240,
        marksBalance: 80,
        rankName: 'THE FIGHTER',
        rankOrder: 3,
        nextRankThreshold: 500,
        streakWeeks: 4,
        openChallenges: [
          HomeChallenge(
              title: 'Tập đều mỗi tuần',
              target: 3,
              progressValue: 1,
              rewardDp: 30,
              rewardMarks: 10,
              endsAt: DateTime.utc(2026, 12, 10)),
          HomeChallenge(
              title: 'Thử thách mới',
              target: 2,
              progressValue: null,
              rewardDp: 20,
              rewardMarks: 5,
              endsAt: DateTime.utc(2026, 12, 12)),
        ],
        nextSession: HomeSession(
            title: 'Boxing cơ bản',
            startsAt: DateTime.utc(2026, 12, 5, 10),
            branchName: 'The Corner',
            coachName: 'Coach Nam'),
      );
}

void main() {
  test('HOM-01 maps GET /me/home', () async {
    final dio = createApiDio(
        config: const AppConfig(
            apiBaseUrl: 'http://test.local/api/v1', tenantCode: 'hvp'),
        tokens: MemoryTokenStore(
            const StoredTokens(accessToken: 'a', refreshToken: 'r')));
    final adapter = ScriptedAdapter((_) => okEnvelope(<String, dynamic>{
          'fullName': 'An Võ',
          'dpBalance': 240,
          'marksBalance': 80,
          'rankName': 'THE FIGHTER',
          'rankOrder': 3,
          'nextRankThreshold': 500,
          'currentStreakWeeks': 4,
          'nextSession': <String, dynamic>{
            'title': 'Boxing cơ bản',
            'startsAt': '2026-12-05T10:00:00.000Z',
            'branchName': 'The Corner',
            'coachName': 'Coach Nam'
          },
          'openChallenges': <Map<String, dynamic>>[
            <String, dynamic>{
              'title': 'Tập đều mỗi tuần',
              'target': 3,
              'progressValue': 1,
              'rewardDp': 30,
              'rewardMarks': 10,
              'endsAt': '2026-12-10T00:00:00.000Z'
            },
            <String, dynamic>{
              'title': 'Thử thách mới',
              'target': 2,
              'rewardDp': 20,
              'rewardMarks': 5,
              'endsAt': '2026-12-12T00:00:00.000Z'
            },
          ],
        }));
    dio.httpClientAdapter = adapter;

    final home = await HomeRepositoryImpl(ApiClient(dio)).summary();
    expect(adapter.requests.single.path, '/me/home');
    expect(home.nextSession?.coachName, 'Coach Nam');
    expect(home.openChallenges, hasLength(2));
    expect(home.openChallenges.first.progressValue, 1);
  });

  testWidgets('HOM-02-05 displays the member overview cards', (tester) async {
    await pumpHvp(
        tester,
        const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: StudentHomeScreen()),
        overrides: [homeRepositoryProvider.overrideWithValue(_HomeRepo())]);
    await tester.pump();
    await tester.pump();

    expect(find.text('XIN CHÀO, AN VÕ'), findsOneWidget);
    expect(find.text('THE FIGHTER'), findsOneWidget);
    expect(find.text('80'), findsOneWidget);
    expect(find.text('4 tuần'), findsOneWidget);
    expect(find.text('Tập đều mỗi tuần'), findsOneWidget);
    expect(find.text('Thử thách mới'), findsOneWidget);
    expect(find.text('Boxing cơ bản'), findsOneWidget);
  });
}
