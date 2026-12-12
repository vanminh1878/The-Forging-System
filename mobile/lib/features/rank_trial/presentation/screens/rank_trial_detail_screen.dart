import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_paths.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/error/api_exception.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/async_body.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/hvp_app_bar.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../../../core/widgets/inline_banner.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../domain/rank_trial.dart';
import '../providers/rank_trial_providers.dart';
import '../widgets/rank_trial_arena.dart';
import '../widgets/rank_trial_comparison.dart';
import '../widgets/rank_trial_decision_form.dart';
import '../widgets/rank_trial_promoted_view.dart';
import '../widgets/rank_trial_status_chip.dart';

/// One learner with the decision: coach grading (RT-06) and admin approval of
/// the honorary rank (RT-08).
class RankTrialDetailScreen extends ConsumerStatefulWidget {
  const RankTrialDetailScreen({
    super.key,
    required this.trialId,
    required this.audience,
  });

  final String trialId;
  final RankTrialAudience audience;

  @override
  ConsumerState<RankTrialDetailScreen> createState() =>
      _RankTrialDetailScreenState();
}

class _RankTrialDetailScreenState extends ConsumerState<RankTrialDetailScreen> {
  /// Set once "Đạt" is accepted; the screen then celebrates.
  RankTrial? _promoted;

  /// Back to the queue, also when this screen was opened by its own address
  /// (a reload on web) and there is nothing underneath to pop.
  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(widget.audience == RankTrialAudience.admin
          ? AdminPaths.rankTrials
          : CoachPaths.rankTrial);
    }
  }

  @override
  Widget build(BuildContext context) {
    final promoted = _promoted;
    if (promoted != null) {
      return Scaffold(
        body: SafeArea(
          child: RankTrialPromotedView(trial: promoted, onDone: _leave),
        ),
      );
    }

    final value = ref.watch(rankTrialDetailProvider(widget.trialId));
    final submitting =
        ref.watch(rankTrialDecisionProvider.select((s) => s.submitting));
    final error = value.error;
    final missing = error is ApiException && error.statusCode == 404;
    return PopScope(
      // Leaving mid-request would hide whether the decision was recorded.
      canPop: !submitting,
      child: Scaffold(
        appBar: const HvpAppBar(
          title: 'Chi tiết thí sinh',
          titleIcon: HvpIcons.userFill,
        ),
        body: missing
            ? EmptyState(
                icon: HvpIcons.trophy,
                title: 'Yêu cầu không còn tồn tại',
                actionLabel: 'Quay lại',
                onAction: _leave,
              )
            : AsyncBody<RankTrial>(
                value: value,
                onRetry: () =>
                    ref.invalidate(rankTrialDetailProvider(widget.trialId)),
                builder: (context, trial) => _body(trial),
              ),
      ),
    );
  }

  Widget _body(RankTrial trial) {
    final ladder = ref.watch(rankTrialLadderProvider).valueOrNull ??
        const <int, RankTrialRank>{};
    final now = ref.watch(rankTrialNowProvider);
    final waiting = trial.status.isOpen && trial.requestedAt != null
        ? rankTrialWaitingDays(trial.requestedAt!, now)
        : null;
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: <Widget>[
        RankTrialArena(
          trial: trial,
          currentName: ladder[trial.currentRankOrder]?.name,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              RankTrialComparison(
                trial: trial,
                waitingDays: waiting,
                requirement: ladder[trial.targetRankOrder],
              ),
              const SizedBox(height: 10),
              _Facts(trial: trial),
              const SizedBox(height: 14),
              if (widget.audience.canDecide(trial))
                RankTrialDecisionForm(
                  trial: trial,
                  onDecided: (decision) {
                    if (decision == RankTrialDecision.pass) {
                      setState(() => _promoted = trial);
                    } else {
                      _leave();
                    }
                  },
                )
              else if (trial.status.isOpen)
                const InlineBanner(
                  tone: ChipTone.info,
                  icon: HvpIcons.info,
                  message: 'Hạng này do Quản trị viên phê duyệt.',
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Dates, who decides and, once decided, the result and the note.
class _Facts extends StatelessWidget {
  const _Facts({required this.trial});

  final RankTrial trial;

  @override
  Widget build(BuildContext context) {
    final decider = trial.approverRole == RankTrialApprover.admin
        ? 'Quản trị viên duyệt'
        : '${trial.approverRole.label} chấm';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (!trial.status.isOpen) ...<Widget>[
          RankTrialStatusChip(status: trial.status),
          const SizedBox(height: 8),
        ],
        Wrap(
          spacing: 16,
          runSpacing: 6,
          children: <Widget>[
            if (trial.requestedAt != null)
              IconLabel(
                icon: HvpIcons.event,
                label: 'Gửi ${formatDate(trial.requestedAt!)}',
              ),
            IconLabel(icon: HvpIcons.shield, label: decider),
            if (trial.evaluatedAt != null)
              IconLabel(
                icon: HvpIcons.checkCircle,
                label: 'Chấm ${formatDate(trial.evaluatedAt!)}',
              ),
          ],
        ),
        if (trial.resultNote != null) ...<Widget>[
          const SizedBox(height: 6),
          IconLabel(icon: HvpIcons.note, label: trial.resultNote!),
        ],
      ],
    );
  }
}
