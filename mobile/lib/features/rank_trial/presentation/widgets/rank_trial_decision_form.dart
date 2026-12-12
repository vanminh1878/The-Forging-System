import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/hvp_icons.dart';
import '../../../../core/widgets/hvp_bottom_sheet.dart';
import '../../../../core/widgets/hvp_button.dart';
import '../../../../core/widgets/hvp_text_field.dart';
import '../../../../core/widgets/hvp_toast.dart';
import '../../domain/rank_trial.dart';
import '../providers/rank_trial_providers.dart';

/// Note plus the "Đạt" / "Không đạt" actions of an open request (RT-06, RT-08).
class RankTrialDecisionForm extends ConsumerStatefulWidget {
  const RankTrialDecisionForm({
    super.key,
    required this.trial,
    required this.onDecided,
  });

  final RankTrial trial;

  /// Called once the server has accepted the decision.
  final VoidCallback onDecided;

  @override
  ConsumerState<RankTrialDecisionForm> createState() =>
      _RankTrialDecisionFormState();
}

class _RankTrialDecisionFormState extends ConsumerState<RankTrialDecisionForm> {
  final _formKey = GlobalKey<FormState>();
  final _note = TextEditingController();
  bool _submitted = false;
  RankTrialDecision? _sending;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _decide(RankTrialDecision decision) async {
    setState(() => _submitted = true);
    if (!_formKey.currentState!.validate()) return;

    final trial = widget.trial;
    final passing = decision == RankTrialDecision.pass;
    final confirmed = await showConfirmSheet(
      context,
      title: passing ? 'Xác nhận Đạt' : 'Xác nhận Không đạt',
      message: passing
          ? '${trial.memberName} sẽ được nâng lên ${trial.targetRankName}. Kết quả không thể hoàn tác.'
          : '${trial.memberName} giữ nguyên hạng hiện tại. Kết quả không thể hoàn tác.',
      confirmLabel: passing ? 'Đạt' : 'Không đạt',
      destructive: !passing,
    );
    if (!confirmed || !mounted) return;

    setState(() => _sending = decision);
    final sent = await ref.read(rankTrialDecisionProvider.notifier).run(
          () => ref
              .read(rankTrialRepositoryProvider)
              .decide(trial.id, decision, note: _note.text),
        );
    if (!mounted) return;
    setState(() => _sending = null);
    if (sent) {
      HvpToast.success(
        context,
        passing ? 'Đã ghi nhận kết quả Đạt.' : 'Đã ghi nhận kết quả Không đạt.',
      );
      widget.onDecided();
      return;
    }
    HvpToast.error(
      context,
      ref.read(rankTrialDecisionProvider).error ??
          'Không gửi được kết quả. Vui lòng thử lại.',
    );
    // A refusal usually means the request changed; show its current state.
    ref.invalidate(rankTrialDetailProvider(trial.id));
  }

  @override
  Widget build(BuildContext context) {
    final submitting =
        ref.watch(rankTrialDecisionProvider.select((s) => s.submitting));
    return Form(
      key: _formKey,
      // Errors appear on submit, then follow the typing.
      autovalidateMode: _submitted
          ? AutovalidateMode.onUserInteraction
          : AutovalidateMode.disabled,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _note,
            builder: (context, value, _) => HvpTextField(
              label: 'Ghi chú',
              controller: _note,
              maxLines: 4,
              maxLength: rankTrialNoteMaxLength,
              enabled: !submitting,
              textCapitalization: TextCapitalization.sentences,
              helper:
                  'Không bắt buộc · ${value.text.trim().length}/$rankTrialNoteMaxLength ký tự',
              validator: validateRankTrialNote,
            ),
          ),
          const SizedBox(height: 16),
          HvpButton.primary(
            label: 'Đạt',
            icon: HvpIcons.checkCircle,
            expand: true,
            loading: submitting && _sending == RankTrialDecision.pass,
            onPressed:
                submitting ? null : () => _decide(RankTrialDecision.pass),
          ),
          const SizedBox(height: 12),
          HvpButton.danger(
            label: 'Không đạt',
            icon: HvpIcons.xCircle,
            expand: true,
            loading: submitting && _sending == RankTrialDecision.fail,
            onPressed:
                submitting ? null : () => _decide(RankTrialDecision.fail),
          ),
        ],
      ),
    );
  }
}
