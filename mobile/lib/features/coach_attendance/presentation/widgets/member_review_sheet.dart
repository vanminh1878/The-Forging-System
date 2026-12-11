import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/hvp_bottom_sheet.dart';
import '../../../../core/widgets/hvp_button.dart';
import '../../../../core/widgets/hvp_text_field.dart';
import '../../../../core/widgets/hvp_toast.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../../../core/widgets/inline_banner.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../schedule/domain/schedule_models.dart' show SessionStatus;
import '../../domain/review.dart';
import '../../domain/roster_member.dart';
import '../coach_attendance_providers.dart';
import 'bulk_review_sheet.dart';
import 'review_form.dart';
import 'roster_tile.dart';

/// Evaluates one learner (ATT-13), or edits the note of a passed one. Reloads
/// the session and tells the coach what was recorded.
Future<void> reviewMember(
  BuildContext context,
  WidgetRef ref, {
  required String sessionId,
  required RosterMember member,
}) async {
  ref.read(reviewSubmitProvider.notifier).reset();
  final result = await showHvpSheet<_Saved>(
    context,
    title: member.canReview ? 'Đánh giá học viên' : 'Ghi chú của Coach',
    builder: (_) => _MemberReviewBody(sessionId: sessionId, member: member),
  );
  if (result == null || !context.mounted) return;
  refreshAfterReview(ref, sessionId);
  final outcome = result.outcome;
  if (outcome == null) {
    HvpToast.success(context, 'Đã lưu ghi chú');
  } else if (outcome.warnings.isEmpty) {
    HvpToast.success(context, savedMessage(outcome));
  } else {
    await showBulkResult(
      context,
      BulkOutcome(<BulkItem>[
        BulkItem(memberId: member.memberId, outcome: outcome),
      ]),
      <RosterMember>[member],
    );
  }
}

/// One line saying what a saved verdict did.
String savedMessage(ReviewOutcome o) => switch (o.status) {
      SessionStatus.confirmedPass => o.dpAwarded > 0
          ? 'Đã xác nhận Đạt: +${formatInt(o.dpAwarded)} DP, +${formatInt(o.marksAwarded)} Marks'
          : 'Đã xác nhận Đạt',
      SessionStatus.confirmedFail => 'Đã lưu: chưa đạt ngưỡng hoàn thành',
      SessionStatus.absent => o.sessionRefunded
          ? 'Đã đánh dấu vắng và hoàn 1 lượt tập'
          : 'Đã đánh dấu vắng',
      _ => 'Đã lưu đánh giá',
    };

/// [outcome] is null when only the note was saved.
class _Saved {
  const _Saved([this.outcome]);

  final ReviewOutcome? outcome;
}

class _MemberReviewBody extends ConsumerWidget {
  const _MemberReviewBody({required this.sessionId, required this.member});

  final String sessionId;
  final RosterMember member;

  Future<void> _save(BuildContext context, WidgetRef ref,
      Future<_Saved> Function() send) async {
    _Saved? saved;
    final done = await ref
        .read(reviewSubmitProvider.notifier)
        .run(() async => saved = await send());
    if (done && context.mounted) Navigator.of(context).pop(saved);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.txt;
    final state = ref.watch(reviewSubmitProvider);
    final repository = ref.read(coachAttendanceRepositoryProvider);
    final checkin = member.checkinAt;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(member.fullName, style: t.titleM),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              RosterStatusChip(status: member.status),
              if (checkin != null)
                IconLabel(
                    icon: HvpIcons.login,
                    label: 'Check-in ${formatTime(checkin)}'),
            ],
          ),
          const SizedBox(height: 12),
          if (member.canReview)
            ReviewForm(
              submitLabel: 'Lưu đánh giá',
              submitting: state.submitting,
              error: state.error,
              canBePresent: member.hasCheckedIn,
              quota: ref.watch(attitudeQuotaProvider).valueOrNull,
              initialPresent: member.status != SessionStatus.absent,
              initialPercent: member.completionPercent,
              initialNote: member.coachNote,
              hint: member.hasCheckedIn
                  ? null
                  : 'Học viên chưa check-in nên chỉ chấm được vắng. Nhờ lễ tân check-in hộ nếu học viên có mặt.',
              onSubmit: (input) => _save(
                context,
                ref,
                () async => _Saved(
                    await repository.review(sessionId, member.memberId, input)),
              ),
            )
          else
            _NoteForm(
              member: member,
              submitting: state.submitting,
              error: state.error,
              onSubmit: (note) => _save(context, ref, () async {
                await repository.saveNote(sessionId, member.memberId, note);
                return const _Saved();
              }),
            ),
        ],
      ),
    );
  }
}

/// A passed session is final: only the note can still change.
class _NoteForm extends StatefulWidget {
  const _NoteForm({
    required this.member,
    required this.submitting,
    required this.onSubmit,
    this.error,
  });

  final RosterMember member;
  final bool submitting;
  final String? error;
  final ValueChanged<String> onSubmit;

  @override
  State<_NoteForm> createState() => _NoteFormState();
}

class _NoteFormState extends State<_NoteForm> {
  late final _note = TextEditingController(text: widget.member.coachNote ?? '');

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final error = widget.error;
    final percent = widget.member.completionPercent;
    final result = <String>[
      if (percent != null) 'Hoàn thành $percent%',
      if (widget.member.dpAwarded > 0)
        '+${formatInt(widget.member.dpAwarded)} DP',
    ].join(' · ');
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        InlineBanner(
          tone: ChipTone.info,
          message: <String>[
            'Buổi đã xác nhận Đạt nên không chấm lại được.',
            if (result.isNotEmpty) result,
          ].join('\n'),
        ),
        const SizedBox(height: 12),
        HvpTextField(
          label: 'Ghi chú của Coach',
          controller: _note,
          autofocus: true,
          maxLines: 3,
          maxLength: ReviewLimits.note,
          textCapitalization: TextCapitalization.sentences,
          helper: 'Để trống rồi lưu nếu muốn xoá ghi chú.',
        ),
        if (error != null) ...<Widget>[
          const SizedBox(height: 8),
          InlineBanner(message: error),
        ],
        const SizedBox(height: 12),
        HvpButton.gold(
          label: widget.submitting ? 'Đang xử lý…' : 'Lưu ghi chú',
          icon: HvpIcons.check,
          expand: true,
          loading: widget.submitting,
          onPressed: widget.submitting
              ? null
              : () => widget.onSubmit(_note.text.trim()),
        ),
      ],
    );
  }
}
