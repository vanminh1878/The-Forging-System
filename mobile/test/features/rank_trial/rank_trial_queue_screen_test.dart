import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/core/widgets/shimmer_box.dart';
import 'package:hvp_forging/features/rank_trial/domain/rank_trial.dart';
import 'package:hvp_forging/features/rank_trial/presentation/screens/rank_trial_detail_screen.dart';

import 'fixtures.dart';

void main() {
  group('RT-05 coach queue', () {
    testWidgets('shows a placeholder while loading', (tester) async {
      final repo = FakeRankTrials()..queueGate = Completer<void>();
      await pumpRankTrials(tester, repo, settle: false);
      await tester.pump();

      expect(find.byType(ShimmerList), findsOneWidget);
      repo.queueGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('NGUYỄN VĂN AN'), findsOneWidget);
    });

    testWidgets('puts the longest waiting learner on the poster',
        (tester) async {
      final repo = FakeRankTrials(items: <RankTrial>[
        trial(),
        trial(
          id: 't2',
          memberName: 'Lê Thảo',
          dp: 16450,
          requestedAt: DateTime.utc(2026, 3, 8, 2),
        ),
      ]);
      await pumpRankTrials(tester, repo);

      expect(find.text('THÍ SINH CHỜ CHẤM'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('THÍ SINH 01'), findsOneWidget);
      expect(find.text('CHỜ 12 NGÀY'), findsOneWidget);
      expect(find.text('THĂNG CẤP'), findsOneWidget);
      expect(find.text('Hạng hiện tại'), findsOneWidget);
      expect(find.text('THE FIGHTER'), findsOneWidget);
      expect(find.text('THE UNBROKEN'), findsOneWidget);
      expect(find.text('15.200 DP lúc gửi'), findsOneWidget);
      expect(find.text('Đạt mốc 15.000'), findsOneWidget);
      expect(find.text('CHẤM ĐIỂM'), findsOneWidget);
      expect(find.text('Chờ Admin duyệt'), findsNothing);
      expect(find.text('1 / 1'), findsNothing);
      expect(repo.queueCalls, <QueueCall>[(approver: null, page: 1)]);

      expect(find.text('THÍ SINH TIẾP THEO'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('02 · LÊ THẢO'), 200);
      expect(find.text('16.450 DP'), findsOneWidget);
      expect(find.text('Chờ 5 ngày'), findsOneWidget);
    });

    testWidgets('says when the DP sent is under the threshold', (tester) async {
      await pumpRankTrials(
          tester, FakeRankTrials(items: <RankTrial>[trial(dp: 14999)]));

      expect(find.text('Chưa đạt mốc 15.000'), findsOneWidget);
    });

    testWidgets('works without the rank ladder', (tester) async {
      final repo = FakeRankTrials(
        ladderError: const ApiException(
            code: 'NETWORK_ERROR', message: 'Mất kết nối mạng'),
      );
      await pumpRankTrials(tester, repo);

      expect(find.text('NGUYỄN VĂN AN'), findsOneWidget);
      expect(find.text('15.200 DP lúc gửi'), findsOneWidget);
      expect(find.textContaining('mốc'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an empty queue offers to reload', (tester) async {
      final repo = FakeRankTrials(items: <RankTrial>[]);
      await pumpRankTrials(tester, repo);

      expect(find.text('KHÔNG CÓ THÍ SINH NÀO ĐANG CHỜ'), findsOneWidget);
      await tester.tap(find.text('TẢI LẠI'));
      await tester.pumpAndSettle();
      expect(repo.queueCalls.length, 2);
    });

    testWidgets('an error can be retried', (tester) async {
      final repo = FakeRankTrials(
        queueError: const ApiException(
            code: 'NETWORK_ERROR', message: 'Mất kết nối mạng'),
      );
      await pumpRankTrials(tester, repo);
      expect(find.text('Mất kết nối mạng'), findsOneWidget);

      repo.queueError = null;
      await tester.tap(find.text('THỬ LẠI'));
      await tester.pumpAndSettle();
      expect(find.text('NGUYỄN VĂN AN'), findsOneWidget);
    });

    testWidgets('pages through the queue', (tester) async {
      final repo = FakeRankTrials(totalPages: 2);
      await pumpRankTrials(tester, repo);

      expect(find.text('1 / 2'), findsOneWidget);
      await tester.tap(find.text('Trang sau'));
      await tester.pumpAndSettle();

      expect(find.text('2 / 2'), findsOneWidget);
      expect(repo.queueCalls.last, (approver: null, page: 2));
    });

    testWidgets('a page emptied by decisions leads back to the first page',
        (tester) async {
      final repo = FakeRankTrials(totalPages: 2);
      await pumpRankTrials(tester, repo);
      repo.items = <RankTrial>[];
      await tester.tap(find.text('Trang sau'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('VỀ TRANG ĐẦU'));
      await tester.pumpAndSettle();

      expect(find.text('KHÔNG CÓ THÍ SINH NÀO ĐANG CHỜ'), findsOneWidget);
    });

    testWidgets('opens a request and reloads the queue on return',
        (tester) async {
      final repo = FakeRankTrials();
      await pumpRankTrials(tester, repo);

      await tester.tap(find.text('NGUYỄN VĂN AN'));
      await tester.pumpAndSettle();
      expect(find.byType(RankTrialDetailScreen), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(repo.queueCalls.length, 2);
    });

    testWidgets('renders a very long name in the light theme', (tester) async {
      final repo = FakeRankTrials(
        items: <RankTrial>[
          trial(memberName: 'Nguyễn Hoàng Phương Thảo Nguyên ' * 5),
        ],
      );
      await pumpRankTrials(tester, repo, themeMode: ThemeMode.light);

      expect(tester.takeException(), isNull);
    });
  });

  group('RT-07 admin queue', () {
    testWidgets('starts on the ranks waiting for an admin', (tester) async {
      final repo = FakeRankTrials(items: <RankTrial>[trial(), adminTrial]);
      await pumpRankTrials(tester, repo, audience: RankTrialAudience.admin);

      expect(
          repo.queueCalls.single, (approver: RankTrialApprover.admin, page: 1));
      expect(find.text('TRẦN THỊ BÌNH'), findsOneWidget);
      expect(find.text('NGUYỄN VĂN AN'), findsNothing);
      expect(find.text('ỨNG VIÊN THE LEGACY'), findsOneWidget);
      expect(find.text('XÉT DUYỆT'), findsOneWidget);
      expect(find.textContaining('nằm ở mục “Tất cả”'), findsOneWidget);
    });

    testWidgets('"Tất cả" adds the coach ranks and restarts at page 1',
        (tester) async {
      final repo = FakeRankTrials(
        items: <RankTrial>[trial(), adminTrial],
        totalPages: 2,
      );
      await pumpRankTrials(tester, repo, audience: RankTrialAudience.admin);
      await tester.tap(find.text('Trang sau'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tất cả'));
      await tester.pumpAndSettle();

      expect(repo.queueCalls.last, (approver: null, page: 1));
      expect(find.text('NGUYỄN VĂN AN'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('02 · TRẦN THỊ BÌNH'), 200);
      expect(find.textContaining('nằm ở mục'), findsNothing);
    });
  });
}
