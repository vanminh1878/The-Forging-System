import 'dart:async';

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
import 'package:hvp_forging/features/home/presentation/widgets/home_card.dart';
import 'package:hvp_forging/features/home/presentation/widgets/home_challenges_section.dart';
import 'package:hvp_forging/features/home/presentation/widgets/home_loading.dart';
import 'package:hvp_forging/features/home/presentation/widgets/home_stats_section.dart';
import 'package:hvp_forging/features/membership/domain/membership_models.dart';
import 'package:hvp_forging/features/membership/presentation/providers/membership_providers.dart';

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
            id: 'session-1',
            title: 'Boxing cơ bản',
            startsAt: DateTime.utc(2026, 12, 5, 10),
            endsAt: DateTime.utc(2026, 12, 5, 11, 30),
            branchName: 'The Corner',
            coachName: 'Coach Nam'),
      );
}

void main() {
  for (final scale in [1.0, 1.3]) {
    testWidgets('Home stat cards have equal height at text scale $scale',
        (tester) async {
      await pumpHvp(
        tester,
        MediaQuery(
          data: MediaQueryData(
              disableAnimations: true, textScaler: TextScaler.linear(scale)),
          child: const Scaffold(
              body: Center(
                  child: SizedBox(
                      width: 288,
                      child:
                          HomeStatsSection(marks: 123456, streakWeeks: 12)))),
        ),
      );
      final marksCard = find.ancestor(
          of: find.text('MARKS KHẢ DỤNG'), matching: find.byType(HomeCard));
      final streakCard = find.ancestor(
          of: find.text('CHUỖI TẬP'), matching: find.byType(HomeCard));
      expect(
          tester.getSize(marksCard).height, tester.getSize(streakCard).height);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Home shows a layout skeleton while the summary loads',
      (tester) async {
    final summary = Completer<HomeSummary>();
    await pumpHvp(
      tester,
      const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: StudentHomeScreen()),
      overrides: [
        homeSummaryProvider.overrideWith((ref) => summary.future),
        myMembershipProvider.overrideWith((ref) async => const MyMembership(
              memberStatus: MemberStatus.active,
              renewNotice: RenewNotice.noPackage,
            )),
      ],
    );
    expect(find.byType(HomeLoading), findsOneWidget);
    expect(find.text('Chưa có thử thách đang mở'), findsNothing);
    summary.complete(await _HomeRepo().summary());
    await tester.pump();
    await tester.pump();
    expect(find.byType(HomeLoading), findsNothing);
    expect(find.text('Xin chào, An Võ'), findsOneWidget);
  });

  testWidgets('Home shows a membership skeleton while other data is available',
      (tester) async {
    final membership = Completer<MyMembership>();
    await pumpHvp(
      tester,
      const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: StudentHomeScreen()),
      overrides: [
        homeRepositoryProvider.overrideWithValue(_HomeRepo()),
        myMembershipProvider.overrideWith((ref) => membership.future),
      ],
    );
    await tester.pump();
    await tester.pump();
    expect(find.byType(HomeMembershipLoading), findsOneWidget);
    expect(find.text('THE FIGHTER'), findsOneWidget);
    membership.complete(const MyMembership(
        memberStatus: MemberStatus.active, renewNotice: RenewNotice.noPackage));
    await tester.pump();
    await tester.pump();
    expect(find.byType(HomeMembershipLoading), findsNothing);
    expect(find.text('Chưa có gói tập'), findsOneWidget);
  });

  testWidgets('Refresh retains summary and waits for both requests',
      (tester) async {
    final summary = await _HomeRepo().summary();
    final nextSummary = Completer<HomeSummary>();
    final nextMembership = Completer<MyMembership>();
    const membership = MyMembership(
        memberStatus: MemberStatus.active, renewNotice: RenewNotice.noPackage);
    var summaryCalls = 0;
    var membershipCalls = 0;
    await pumpHvp(
      tester,
      const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: StudentHomeScreen()),
      overrides: [
        homeSummaryProvider.overrideWith((ref) =>
            ++summaryCalls == 1 ? Future.value(summary) : nextSummary.future),
        myMembershipProvider.overrideWith((ref) => ++membershipCalls == 1
            ? Future.value(membership)
            : nextMembership.future),
      ],
    );
    await tester.pump();
    await tester.pump();
    var finished = false;
    final refresh = tester
        .widget<RefreshIndicator>(find.byType(RefreshIndicator))
        .onRefresh()
        .then((_) => finished = true);
    await tester.pump();
    expect(find.text('Xin chào, An Võ'), findsOneWidget);
    expect(find.byType(HomeLoading), findsNothing);
    nextSummary.complete(summary);
    await tester.pump();
    expect(finished, isFalse);
    nextMembership.complete(membership);
    await refresh;
    await tester.pump();
    expect(finished, isTrue);
  });

  testWidgets('Home challenge cards have equal width and show at most three',
      (tester) async {
    final challenges = List.generate(
      4,
      (i) => HomeChallenge(
        title: i == 0 ? 'Ngắn' : 'Thử thách số $i',
        target: 3,
        progressValue: null,
        rewardDp: 1,
        rewardMarks: 1,
        endsAt: DateTime.utc(2026, 12, 31),
      ),
    );
    await pumpHvp(
        tester, Scaffold(body: HomeChallengesSection(challenges: challenges)));
    final cards = find.byType(HomeCard);
    expect(cards, findsNWidgets(3));
    final widths = tester
        .widgetList(cards)
        .map((widget) => tester.getSize(find.byWidget(widget)).width)
        .toSet();
    expect(widths, hasLength(1));
    expect(find.text('Thử thách số 3'), findsNothing);
  });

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
            'id': 'session-1',
            'title': 'Boxing cơ bản',
            'startsAt': '2026-12-05T10:00:00.000Z',
            'endsAt': '2026-12-05T11:30:00.000Z',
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
    expect(home.nextSession?.id, 'session-1');
    expect(home.nextSession?.endsAt, DateTime.utc(2026, 12, 5, 11, 30));
    expect(home.openChallenges, hasLength(2));
    expect(home.openChallenges.first.progressValue, 1);
  });

  testWidgets('HOM-02-05 displays the member overview cards', (tester) async {
    await pumpHvp(
        tester,
        const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: StudentHomeScreen()),
        overrides: [
          homeRepositoryProvider.overrideWithValue(_HomeRepo()),
          myMembershipProvider.overrideWith((ref) async => const MyMembership(
                memberStatus: MemberStatus.active,
                renewNotice: RenewNotice.ok,
                current: MemberPackage(
                  id: 'p1',
                  name: 'BOOK III',
                  isTrial: false,
                  startDate: '2026-01-01',
                  totalSessions: 36,
                  usedSessions: 35,
                  sessionsRemaining: 1,
                ),
              )),
        ]);
    await tester.pump();
    await tester.pump();

    expect(find.text('Xin chào, An Võ'), findsOneWidget);
    expect(find.text('BOOK III'), findsOneWidget);
    expect(find.text('QR CHECK-IN'), findsOneWidget);
    expect(find.text('Đã tập 35/36 buổi'), findsOneWidget);
    expect(find.text('1 buổi còn lại'), findsOneWidget);
    expect(find.text('Theo dõi hành trình luyện tập của bạn hôm nay.'),
        findsNothing);
    expect(find.text('THE FIGHTER'), findsOneWidget);
    expect(find.text('80'), findsOneWidget);
    expect(find.text('4 tuần'), findsOneWidget);
    expect(find.text('Tập đều mỗi tuần'), findsOneWidget);
    expect(find.text('Thử thách mới'), findsOneWidget);
    expect(find.textContaining('Chưa có tiến độ'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Boxing cơ bản'), 250,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Boxing cơ bản'), findsOneWidget);
    expect(find.text('Xem lịch →'), findsOneWidget);
    expect(find.text('Xem nội dung ›'), findsOneWidget);
    expect(find.text('T7 · 17:00–18:30'), findsOneWidget);
  });

  testWidgets('Home keeps member overview when membership fails',
      (tester) async {
    await pumpHvp(
        tester,
        const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: StudentHomeScreen()),
        overrides: [
          homeRepositoryProvider.overrideWithValue(_HomeRepo()),
          myMembershipProvider
              .overrideWith((ref) async => throw Exception('offline')),
        ]);
    await tester.pump();
    await tester.pump();
    expect(find.text('Không tải được thông tin gói tập'), findsOneWidget);
    expect(find.text('Thử lại'), findsOneWidget);
    expect(find.text('THE FIGHTER'), findsOneWidget);
  });

  testWidgets('Home displays unlimited sessions without a usage bar',
      (tester) async {
    await pumpHvp(
        tester,
        const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: StudentHomeScreen()),
        overrides: [
          homeRepositoryProvider.overrideWithValue(_HomeRepo()),
          myMembershipProvider.overrideWith((ref) async => const MyMembership(
                memberStatus: MemberStatus.active,
                renewNotice: RenewNotice.ok,
                current: MemberPackage(
                  id: 'unlimited',
                  name: 'Không giới hạn',
                  isTrial: false,
                  startDate: null,
                  usedSessions: 5,
                ),
              )),
        ]);
    await tester.pump();
    await tester.pump();
    expect(find.text('Đã tập 5 buổi · Không giới hạn'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });
}
