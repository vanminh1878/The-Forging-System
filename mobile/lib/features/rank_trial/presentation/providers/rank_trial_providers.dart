import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/network_providers.dart';
import '../../../../core/state/submit_notifier.dart';
import '../../data/rank_trial_api.dart';
import '../../data/rank_trial_repository_impl.dart';
import '../../domain/rank_trial.dart';
import '../../domain/rank_trial_repository.dart';

final rankTrialRepositoryProvider = Provider<RankTrialRepository>(
  (ref) => RankTrialRepositoryImpl(RankTrialApi(ref.watch(apiClientProvider))),
);

final rankTrialQueueProvider = FutureProvider.autoDispose
    .family<RankTrialPage, ({RankTrialApprover? approver, int page})>(
  (ref, filter) => ref
      .watch(rankTrialRepositoryProvider)
      .openQueue(approver: filter.approver, page: filter.page),
);

final rankTrialDetailProvider =
    FutureProvider.autoDispose.family<RankTrial, String>(
  (ref, id) => ref.watch(rankTrialRepositoryProvider).detail(id),
);

/// The ladder keyed by rank order. Screens work without it while it loads or
/// when it fails: only the requirement column is left blank.
final rankTrialLadderProvider =
    FutureProvider.autoDispose<Map<int, RankTrialRank>>((ref) async {
  final ranks = await ref.watch(rankTrialRepositoryProvider).ladder();
  return <int, RankTrialRank>{for (final rank in ranks) rank.order: rank};
});

/// Clock for the waiting days; tests override it.
final rankTrialNowProvider = Provider.autoDispose<DateTime>(
  (ref) => DateTime.now(),
);

final rankTrialDecisionProvider =
    NotifierProvider<SubmitNotifier, SubmitState>(SubmitNotifier.new);
