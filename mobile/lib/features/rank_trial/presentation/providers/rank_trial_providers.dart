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

final rankTrialDecisionProvider =
    NotifierProvider<SubmitNotifier, SubmitState>(SubmitNotifier.new);
