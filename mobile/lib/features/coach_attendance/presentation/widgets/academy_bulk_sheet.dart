import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/widgets/hvp_bottom_sheet.dart';
import '../../../../core/widgets/hvp_button.dart';
import '../../../../core/widgets/hvp_filter_chip.dart';
import '../../../../core/widgets/hvp_toast.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../../../core/widgets/inline_banner.dart';
import '../../domain/academy.dart';
import '../../domain/roster_member.dart';
import '../coach_attendance_providers.dart';

/// Most learners one request takes (docs/api/attendance.md).
const int academyBatchLimit = 100;

/// A result for every learner of an exam session (ATD-08): the coach picks
/// Đạt or Không đạt per person, then saves them together. Reloads the session
/// and tells the coach what was recorded.
Future<void> recordAcademyResults(
  BuildContext context,
  WidgetRef ref, {
  required String sessionId,
  required List<RosterMember> members,
}) async {
  ref.read(academySubmitProvider.notifier).reset();
  final outcome = await showHvpSheet<AcademyBulkOutcome>(
    context,
    title: 'Kết quả cả buổi',
    builder: (_) => _AcademyBulkBody(sessionId: sessionId, members: members),
  );
  if (outcome == null || !context.mounted) return;
  refreshAfterReview(ref, sessionId);
  await showAcademyBulkResult(context, outcome, members);
}

class _AcademyBulkBody extends ConsumerStatefulWidget {
  const _AcademyBulkBody({required this.sessionId, required this.members});

  final String sessionId;
  final List<RosterMember> members;

  @override
  ConsumerState<_AcademyBulkBody> createState() => _AcademyBulkBodyState();
}

class _AcademyBulkBodyState extends ConsumerState<_AcademyBulkBody> {
  /// The picked result per learner; a learner without a pick is not sent.
  final Map<String, bool> _picked = <String, bool>{};
  bool _submitted = false;

  Future<void> _submit() async {
    setState(() => _submitted = true);
    if (_picked.isEmpty || _picked.length > academyBatchLimit) return;
    final confirmed = await showConfirmSheet(
      context,
      title: 'Lưu kết quả?',
      message:
          'Ghi kết quả cho ${_picked.length} học viên. Đạt là kết quả cuối cùng và được cộng điểm Academy.',
    );
    if (!confirmed || !mounted) return;
    AcademyBulkOutcome? outcome;
    final entries = <AcademyEntry>[
      for (final m in widget.members)
        if (_picked.containsKey(m.memberId))
          AcademyEntry(memberId: m.memberId, passed: _picked[m.memberId]!),
    ];
    final done = await ref.read(academySubmitProvider.notifier).run(() async {
      outcome = await ref
          .read(coachAttendanceRepositoryProvider)
          .recordAcademyResults(widget.sessionId, entries);
    });
    if (done && mounted) Navigator.of(context).pop(outcome);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    final c = context.hvp;
    final state = ref.watch(academySubmitProvider);
    final error = state.error;
    final empty = _submitted && _picked.isEmpty;
    final tooMany = _picked.length > academyBatchLimit;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Chọn kết quả cho từng học viên đã được xác nhận Đạt. Học viên chưa chọn sẽ không được gửi.',
            style: t.caption,
          ),
          const SizedBox(height: 12),
          for (final m in widget.members)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(m.fullName,
                      style: t.bodyL,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                  Text(m.memberCode, style: t.caption),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    children: <Widget>[
                      HvpFilterChip(
                        label: AcademyResult.pass.label,
                        icon: HvpIcons.checkCircle,
                        selected: _picked[m.memberId] == true,
                        onSelected: () =>
                            setState(() => _picked[m.memberId] = true),
                      ),
                      HvpFilterChip(
                        label: AcademyResult.fail.label,
                        icon: HvpIcons.xCircle,
                        selected: _picked[m.memberId] == false,
                        onSelected: () =>
                            setState(() => _picked[m.memberId] = false),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          if (empty)
            IconLabel(
                icon: HvpIcons.warning,
                iconColor: c.red,
                label: 'Chọn kết quả cho ít nhất một học viên.'),
          if (tooMany)
            IconLabel(
                icon: HvpIcons.warning,
                iconColor: c.red,
                label: 'Mỗi lần lưu tối đa $academyBatchLimit học viên.'),
          if (error != null) ...<Widget>[
            const SizedBox(height: 8),
            InlineBanner(message: error),
          ],
          const SizedBox(height: 12),
          HvpButton.gold(
            label: state.submitting
                ? 'Đang xử lý…'
                : 'Lưu kết quả (${_picked.length})',
            icon: HvpIcons.check,
            expand: true,
            loading: state.submitting,
            onPressed: state.submitting ? null : _submit,
          ),
        ],
      ),
    );
  }
}

/// Tells the coach what happened: a toast when everything went through, else a
/// sheet naming who was skipped or got a warning.
Future<void> showAcademyBulkResult(
  BuildContext context,
  AcademyBulkOutcome outcome,
  List<RosterMember> members,
) async {
  final summary = outcome.items.length == 1 && !outcome.items.first.isSkipped
      ? 'Đã ghi kết quả ${outcome.items.first.outcome!.result.label}'
      : 'Đã ghi kết quả ${outcome.recorded}/${outcome.items.length} học viên '
          '(${outcome.passed} đạt, ${outcome.failed} không đạt)';
  if (!outcome.needsAttention) {
    HvpToast.success(context, summary);
    return;
  }
  final names = <String, String>{
    for (final m in members) m.memberId: m.fullName,
  };
  await showHvpSheet<void>(
    context,
    title: summary,
    builder: (sheetContext) {
      final c = sheetContext.hvp;
      final t = sheetContext.txt;
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (final item in outcome.items)
              for (final line in <String>[
                if (item.isSkipped) 'Bỏ qua: ${item.error ?? ''}',
                ...?item.outcome?.warnings,
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(names[item.memberId] ?? 'Học viên', style: t.bodyL),
                      IconLabel(
                        icon: item.isSkipped
                            ? HvpIcons.xCircle
                            : HvpIcons.warning,
                        iconColor: item.isSkipped ? c.red : c.amber,
                        label: line,
                      ),
                    ],
                  ),
                ),
            const SizedBox(height: 8),
            HvpButton.secondary(
              label: 'Đóng',
              expand: true,
              onPressed: () => Navigator.of(sheetContext).pop(),
            ),
          ],
        ),
      );
    },
  );
}
