import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hvp_forging/app/route_paths.dart';
import 'package:hvp_forging/features/rank_trial/domain/rank_trial.dart';
import 'package:hvp_forging/features/rank_trial/domain/rank_trial_repository.dart';
import 'package:hvp_forging/features/rank_trial/presentation/providers/rank_trial_providers.dart';
import 'package:hvp_forging/features/rank_trial/presentation/screens/rank_trial_detail_screen.dart';
import 'package:hvp_forging/features/rank_trial/presentation/screens/rank_trial_queue_screen.dart';

import '../../helpers/test_harness.dart';

RankTrial trial({
  String id = 't1',
  String memberName = 'Nguyễn Văn An',
  int targetRankOrder = 6,
  String targetRankName = 'The Unbroken',
  RankTrialStatus status = RankTrialStatus.pending,
  RankTrialApprover approverRole = RankTrialApprover.coach,
  String? resultNote,
  int dp = 15200,
  DateTime? requestedAt,
  String currentRankName = 'The Fighter',
}) =>
    RankTrial(
      id: id,
      memberName: memberName,
      targetRankName: targetRankName,
      targetRankOrder: targetRankOrder,
      status: status,
      approverRole: approverRole,
      requestedAt: requestedAt ?? DateTime.utc(2026, 3, 1, 2),
      currentRankName: currentRankName,
      dp: dp,
      monthsInRank: 12.5,
      resultNote: resultNote,
    );

final adminTrial = trial(
  id: 't7',
  memberName: 'Trần Thị Bình',
  targetRankOrder: 7,
  targetRankName: 'The Legacy',
  currentRankName: 'The Unbroken',
  dp: 24380,
  approverRole: RankTrialApprover.admin,
);

typedef QueueCall = ({RankTrialApprover? approver, int page});
typedef Decision = ({String id, RankTrialDecision decision, String? note});

/// Twelve days after [trial] was sent.
final fixedNow = DateTime.utc(2026, 3, 13, 2);

const rankLadder = <RankTrialRank>[
  RankTrialRank(
      order: 5, name: 'The Fighter', dpThreshold: 9000, minActiveMonths: 0),
  RankTrialRank(
      order: 6, name: 'The Unbroken', dpThreshold: 15000, minActiveMonths: 0),
  RankTrialRank(
      order: 7, name: 'The Legacy', dpThreshold: 24000, minActiveMonths: 0),
];

class FakeRankTrials implements RankTrialRepository {
  FakeRankTrials({
    List<RankTrial>? items,
    this.totalPages = 1,
    this.queueError,
    this.detailError,
    this.decideError,
    this.ladderError,
  }) : items = items ?? <RankTrial>[trial()];

  List<RankTrial> items;
  int totalPages;
  Object? queueError;
  Object? detailError;
  Object? decideError;
  Object? ladderError;

  /// Set to keep a call in flight until the test completes it.
  Completer<void>? queueGate;
  Completer<void>? decideGate;

  final List<QueueCall> queueCalls = <QueueCall>[];
  final List<Decision> decisions = <Decision>[];

  @override
  Future<RankTrialPage> openQueue({
    RankTrialApprover? approver,
    int page = 1,
  }) async {
    queueCalls.add((approver: approver, page: page));
    await queueGate?.future;
    if (queueError != null) throw queueError!;
    final shown = items
        .where((t) => approver == null || t.approverRole == approver)
        .toList();
    return RankTrialPage(
      items: shown,
      page: page,
      totalPages: totalPages,
      total: shown.length,
    );
  }

  @override
  Future<RankTrial> detail(String id) async {
    if (detailError != null) throw detailError!;
    return items.firstWhere((t) => t.id == id);
  }

  @override
  Future<List<RankTrialRank>> ladder() async {
    if (ladderError != null) throw ladderError!;
    return rankLadder;
  }

  @override
  Future<void> decide(
    String id,
    RankTrialDecision decision, {
    String? note,
  }) async {
    decisions.add((id: id, decision: decision, note: note));
    await decideGate?.future;
    if (decideError != null) throw decideError!;
  }
}

/// Queue + detail behind a real router so push and pop behave as in the app.
Future<void> pumpRankTrials(
  WidgetTester tester,
  FakeRankTrials repository, {
  RankTrialAudience audience = RankTrialAudience.coach,
  String? openTrialId,
  String? startOnTrialId,
  ThemeMode themeMode = ThemeMode.dark,
  bool settle = true,
}) async {
  final isAdmin = audience == RankTrialAudience.admin;
  final queuePath = isAdmin ? AdminPaths.rankTrials : CoachPaths.rankTrial;
  String detailPath(String id) =>
      isAdmin ? AdminPaths.rankTrialDetail(id) : CoachPaths.rankTrialDetail(id);
  final router = GoRouter(
    initialLocation:
        startOnTrialId == null ? queuePath : detailPath(startOnTrialId),
    routes: <RouteBase>[
      GoRoute(
        path: queuePath,
        builder: (_, __) =>
            Scaffold(body: RankTrialQueueScreen(audience: audience)),
      ),
      GoRoute(
        path: isAdmin
            ? AdminPaths.rankTrialDetailPattern
            : CoachPaths.rankTrialDetailPattern,
        builder: (_, state) => RankTrialDetailScreen(
          trialId: state.pathParameters['id']!,
          audience: audience,
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await pumpHvp(
    tester,
    Router<Object>.withConfig(config: router),
    themeMode: themeMode,
    overrides: <Override>[
      rankTrialRepositoryProvider.overrideWithValue(repository),
      rankTrialNowProvider.overrideWithValue(fixedNow),
    ],
  );
  if (openTrialId != null) {
    await tester.pumpAndSettle();
    unawaited(router.push<void>(detailPath(openTrialId)));
  }
  if (settle) await tester.pumpAndSettle();
}
