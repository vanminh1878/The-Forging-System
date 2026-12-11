import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/hvp_bottom_sheet.dart';
import '../../../../core/widgets/hvp_button.dart';
import '../../../../core/widgets/hvp_filter_chip.dart';
import '../../../../core/widgets/hvp_text_field.dart';
import '../../../../core/widgets/hvp_toast.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../../../core/widgets/inline_banner.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../domain/academy.dart';
import '../../domain/roster_member.dart';
import '../coach_attendance_providers.dart';
import 'academy_bulk_sheet.dart';

const String academyChoiceError = 'Vui lòng chọn Đạt hoặc Không đạt.';

/// Records the Academy / exam result of one learner (ATD-05). Reloads the
/// session and tells the coach what was recorded.
Future<void> recordAcademyResult(
  BuildContext context,
  WidgetRef ref, {
  required String sessionId,
  required RosterMember member,
}) async {
  ref.read(academySubmitProvider.notifier).reset();
  final outcome = await showHvpSheet<AcademyOutcome>(
    context,
    title: 'Kết quả kiểm tra',
    builder: (_) => _AcademyResultBody(sessionId: sessionId, member: member),
  );
  if (outcome == null || !context.mounted) return;
  refreshAfterReview(ref, sessionId);
  if (outcome.warnings.isEmpty) {
    HvpToast.success(context, academySavedMessage(outcome));
  } else {
    await showAcademyBulkResult(
      context,
      AcademyBulkOutcome(<AcademyBulkItem>[
        AcademyBulkItem(memberId: member.memberId, outcome: outcome),
      ]),
      <RosterMember>[member],
    );
  }
}

/// One line saying what a saved result did.
String academySavedMessage(AcademyOutcome o) => switch (o.result) {
      AcademyResult.pass => o.academyDp > 0
          ? 'Đã ghi Đạt: +${formatInt(o.academyDp)} DP, +${formatInt(o.academyMarks)} Marks'
          : 'Đã ghi kết quả Đạt',
      AcademyResult.fail => 'Đã ghi kết quả Không đạt',
    };

class _AcademyResultBody extends ConsumerWidget {
  const _AcademyResultBody({required this.sessionId, required this.member});

  final String sessionId;
  final RosterMember member;

  Future<void> _submit(
      BuildContext context, WidgetRef ref, AcademyInput input) async {
    AcademyOutcome? outcome;
    final done = await ref.read(academySubmitProvider.notifier).run(() async {
      outcome = await ref
          .read(coachAttendanceRepositoryProvider)
          .recordAcademyResult(sessionId, member.memberId, input);
    });
    if (done && context.mounted) Navigator.of(context).pop(outcome);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.txt;
    final state = ref.watch(academySubmitProvider);
    final reason = academyBlockReason(member);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(member.fullName, style: t.titleM),
          const SizedBox(height: 4),
          Text(member.memberCode, style: t.caption),
          const SizedBox(height: 12),
          if (reason != null)
            InlineBanner(message: reason, tone: ChipTone.info)
          else
            AcademyResultForm(
              submitting: state.submitting,
              error: state.error,
              initialResult: member.academyResult,
              onSubmit: (input) => _submit(context, ref, input),
            ),
        ],
      ),
    );
  }
}

/// Đạt / Không đạt and a note: the form of one result.
class AcademyResultForm extends StatefulWidget {
  const AcademyResultForm({
    super.key,
    required this.onSubmit,
    this.submitting = false,
    this.error,
    this.initialResult,
  });

  final ValueChanged<AcademyInput> onSubmit;
  final bool submitting;

  /// Refusal of the last attempt; the typed values stay.
  final String? error;
  final AcademyResult? initialResult;

  @override
  State<AcademyResultForm> createState() => _AcademyResultFormState();
}

class _AcademyResultFormState extends State<AcademyResultForm> {
  final _note = TextEditingController();
  late bool? _passed = switch (widget.initialResult) {
    AcademyResult.pass => true,
    AcademyResult.fail => false,
    null => null,
  };
  bool _submitted = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _submit() {
    setState(() => _submitted = true);
    final passed = _passed;
    if (passed == null) return;
    final typed = _note.text.trim();
    widget.onSubmit(
      AcademyInput(passed: passed, note: typed.isEmpty ? null : typed),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    final c = context.hvp;
    final error = widget.error;
    final missing = _submitted && _passed == null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text('Kết quả *', style: t.bodySmall),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          children: <Widget>[
            HvpFilterChip(
              label: AcademyResult.pass.label,
              icon: HvpIcons.checkCircle,
              selected: _passed == true,
              onSelected: () => setState(() => _passed = true),
            ),
            HvpFilterChip(
              label: AcademyResult.fail.label,
              icon: HvpIcons.xCircle,
              selected: _passed == false,
              onSelected: () => setState(() => _passed = false),
            ),
          ],
        ),
        if (missing) ...<Widget>[
          const SizedBox(height: 6),
          IconLabel(
              icon: HvpIcons.warning,
              iconColor: c.red,
              label: academyChoiceError),
        ],
        const SizedBox(height: 12),
        HvpTextField(
          label: 'Ghi chú của Coach',
          controller: _note,
          maxLines: 3,
          maxLength: academyNoteLimit,
          textCapitalization: TextCapitalization.sentences,
        ),
        const SizedBox(height: 8),
        Text(
          'Đạt là kết quả cuối cùng: điểm Academy được cộng một lần và không đổi lại thành Không đạt.',
          style: t.caption,
        ),
        if (error != null) ...<Widget>[
          const SizedBox(height: 8),
          InlineBanner(message: error),
        ],
        const SizedBox(height: 12),
        HvpButton.gold(
          label: widget.submitting ? 'Đang xử lý…' : 'Lưu kết quả',
          icon: HvpIcons.check,
          expand: true,
          loading: widget.submitting,
          onPressed: widget.submitting ? null : _submit,
        ),
      ],
    );
  }
}
