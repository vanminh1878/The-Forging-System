import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_paths.dart';
import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/error/api_exception.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/async_body.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/hvp_app_bar.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/inline_banner.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../domain/rank_trial.dart';
import '../providers/rank_trial_providers.dart';
import '../widgets/rank_trial_decision_form.dart';
import '../widgets/rank_trial_status_chip.dart';

/// One request with its decision: coach grading (RT-06) and admin approval of
/// the honorary rank (RT-08).
class RankTrialDetailScreen extends ConsumerWidget {
  const RankTrialDetailScreen({
    super.key,
    required this.trialId,
    required this.audience,
  });

  final String trialId;
  final RankTrialAudience audience;

  /// Back to the queue, also when this screen was opened by its own address
  /// (a reload on web) and there is nothing underneath to pop.
  void _leave(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(audience == RankTrialAudience.admin
          ? AdminPaths.rankTrials
          : CoachPaths.rankTrial);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(rankTrialDetailProvider(trialId));
    final submitting =
        ref.watch(rankTrialDecisionProvider.select((s) => s.submitting));
    final error = value.error;
    final missing = error is ApiException && error.statusCode == 404;
    return PopScope(
      // Leaving mid-request would hide whether the decision was recorded.
      canPop: !submitting,
      child: Scaffold(
        appBar: const HvpAppBar(
          title: 'Chi tiết Rank Trial',
          titleIcon: HvpIcons.trophy,
        ),
        body: missing
            ? EmptyState(
                icon: HvpIcons.trophy,
                title: 'Yêu cầu không còn tồn tại',
                actionLabel: 'Quay lại',
                onAction: () => _leave(context),
              )
            : AsyncBody<RankTrial>(
                value: value,
                onRetry: () => ref.invalidate(rankTrialDetailProvider(trialId)),
                builder: (context, trial) => ListView(
                  padding: const EdgeInsets.all(16),
                  children: <Widget>[
                    _Summary(trial: trial),
                    const SizedBox(height: 16),
                    if (audience.canDecide(trial))
                      RankTrialDecisionForm(
                        trial: trial,
                        onDecided: () => _leave(context),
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
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.trial});

  final RankTrial trial;

  @override
  Widget build(BuildContext context) {
    return HvpCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(trial.memberName, style: context.txt.titleM),
          const SizedBox(height: 8),
          RankTrialStatusChip(status: trial.status),
          const SizedBox(height: 16),
          _row(context, 'Hạng đăng ký', trial.targetRankName),
          if (trial.currentRankName != null)
            _row(context, 'Hạng khi gửi', trial.currentRankName!),
          if (trial.dp != null)
            _row(context, 'DP khi gửi', formatInt(trial.dp!)),
          if (trial.monthsInRank != null)
            _row(context, 'Thời gian ở hạng',
                '${formatDecimal1(trial.monthsInRank!)} tháng'),
          if (trial.requestedAt != null)
            _row(context, 'Ngày gửi', formatDateTime(trial.requestedAt!)),
          _row(context, 'Người duyệt', trial.approverRole.label),
          if (trial.evaluatedAt != null)
            _row(context, 'Ngày chấm', formatDateTime(trial.evaluatedAt!)),
          if (trial.resultNote != null)
            _row(context, 'Ghi chú', trial.resultNote!),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(flex: 2, child: Text(label, style: context.txt.bodySmall)),
            const SizedBox(width: 12),
            Expanded(flex: 3, child: Text(value, style: context.txt.body)),
          ],
        ),
      );
}
