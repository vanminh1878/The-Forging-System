import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/widgets/hvp_bottom_sheet.dart';
import '../../../../core/widgets/hvp_button.dart';
import '../../../../core/widgets/hvp_toast.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../domain/review.dart';
import '../../domain/roster_member.dart';
import '../coach_attendance_providers.dart';
import 'review_form.dart';

/// One verdict for the selected learners (ATT-12). Resolves to the result once
/// recorded, null when the coach closes the sheet.
Future<BulkOutcome?> showBulkReviewSheet(
  BuildContext context,
  WidgetRef ref, {
  required String sessionId,
  required List<RosterMember> members,
}) {
  ref.read(reviewSubmitProvider.notifier).reset();
  return showHvpSheet<BulkOutcome>(
    context,
    title: 'Đánh giá ${members.length} học viên',
    builder: (_) => _BulkReviewBody(sessionId: sessionId, members: members),
  );
}

class _BulkReviewBody extends ConsumerWidget {
  const _BulkReviewBody({required this.sessionId, required this.members});

  final String sessionId;
  final List<RosterMember> members;

  Future<void> _submit(
      BuildContext context, WidgetRef ref, ReviewInput input) async {
    final confirmed = await showConfirmSheet(
      context,
      title: input.present ? 'Xác nhận có mặt?' : 'Đánh dấu vắng?',
      message: input.present
          ? 'Áp dụng cho ${members.length} học viên. Buổi đã xác nhận Đạt thì không chấm lại được.'
          : 'Áp dụng cho ${members.length} học viên. Lượt tập đã trừ khi check-in sẽ được hoàn lại.',
      destructive: !input.present,
    );
    if (!confirmed || !context.mounted) return;
    BulkOutcome? outcome;
    final done = await ref.read(reviewSubmitProvider.notifier).run(() async {
      outcome = await ref.read(coachAttendanceRepositoryProvider).reviewMany(
            sessionId,
            members.map((m) => m.memberId).toList(growable: false),
            input,
          );
    });
    if (done && context.mounted) Navigator.of(context).pop(outcome);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(reviewSubmitProvider);
    final missing = members.where((m) => !m.hasCheckedIn).length;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: ReviewForm(
        submitLabel: 'Lưu đánh giá',
        submitting: state.submitting,
        error: state.error,
        quota: ref.watch(attitudeQuotaProvider).valueOrNull,
        hint: missing == 0
            ? null
            : '$missing học viên chưa check-in sẽ bị bỏ qua nếu chọn Có mặt.',
        onSubmit: (input) => _submit(context, ref, input),
      ),
    );
  }
}

/// Tells the coach what happened: a toast when everything went through, else a
/// sheet naming who was skipped or got a warning.
Future<void> showBulkResult(
  BuildContext context,
  BulkOutcome outcome,
  List<RosterMember> members,
) async {
  final summary =
      'Đã đánh giá ${outcome.reviewed}/${outcome.items.length} học viên';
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
