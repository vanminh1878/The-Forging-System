import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/chamfer_border.dart';
import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/design/hvp_layout.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/hvp_bottom_sheet.dart';
import '../../../../core/widgets/hvp_button.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/hvp_refresh.dart';
import '../../../../core/widgets/hvp_text_field.dart';
import '../../../../core/widgets/hvp_toast.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../../../core/widgets/inline_banner.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../schedule/domain/schedule_models.dart' show SessionStatus;
import '../../domain/academy.dart';
import '../../domain/roster_member.dart';
import '../coach_attendance_providers.dart';
import 'exam_widgets.dart';

/// Most learners one request takes (docs/api/attendance.md).
const int academyBatchLimit = 100;

/// The results tab of an Academy / exam session (ATD-05, ATD-08): pick Đạt or
/// Không đạt on the list itself, then save everything picked at once.
class AcademyResultsView extends ConsumerWidget {
  const AcademyResultsView({
    super.key,
    required this.sessionId,
    required this.members,
    required this.onRefresh,
    required this.onSaved,
    required this.onShowAttendance,
    this.blockedReason,
  });

  final String sessionId;
  final List<RosterMember> members;
  final Future<void> Function() onRefresh;

  /// Called with what was saved; it outlives this tab, so it may show sheets.
  final void Function(AcademyBulkOutcome outcome) onSaved;
  final VoidCallback onShowAttendance;

  /// Why the session cannot take results now.
  final String? blockedReason;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final form = ref.watch(academyFormProvider(sessionId));
    final notifier = ref.read(academyFormProvider(sessionId).notifier);
    // Only a learner confirmed as passed can get a result.
    final listed = members
        .where((m) => m.status == SessionStatus.confirmedPass)
        .toList(growable: false);
    final others = members.length - listed.length;
    final open = blockedReason == null;
    final entries = <AcademyEntry>[
      for (final m in listed)
        if (canRecordAcademy(m))
          if (form.drafts[m.memberId] case final draft?)
            AcademyEntry(
              memberId: m.memberId,
              passed: draft.passed,
              note: draft.note.trim().isEmpty ? null : draft.note.trim(),
            ),
    ];

    return Column(
      children: <Widget>[
        Expanded(
          child: HvpRefresh(
            onRefresh: onRefresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: HvpLayout.tabPagePadding,
              children: <Widget>[
                if (blockedReason case final reason?) ...<Widget>[
                  IconLabel(
                      icon: HvpIcons.clock,
                      iconColor: context.hvp.amber,
                      label: reason),
                  const SizedBox(height: 8),
                ],
                if (listed.isEmpty)
                  EmptyState(
                    icon: HvpIcons.trophy,
                    title: 'Chưa có ai để ghi kết quả',
                    message:
                        'Chỉ học viên đã được đánh giá Đạt mới ghi được kết quả kiểm tra.',
                    actionLabel: 'Sang Điểm danh',
                    onAction: onShowAttendance,
                  )
                else ...<Widget>[
                  ResultProgressCard(
                    saved: <bool?>[
                      for (final m in listed) _passed(m.academyResult),
                    ],
                    picked: <bool?>[
                      for (final m in listed) form.drafts[m.memberId]?.passed,
                    ],
                  ),
                  const SizedBox(height: 10),
                  const RingRopes(),
                  const SizedBox(height: 7),
                  for (final member in listed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _ResultRow(
                        key: ValueKey<String>(member.memberId),
                        member: member,
                        draft: form.drafts[member.memberId],
                        open: open,
                        enabled: !form.submitting,
                        onPick: (passed) =>
                            notifier.pick(member.memberId, passed),
                        onNote: (note) => notifier.note(member.memberId, note),
                      ),
                    ),
                  if (others > 0)
                    IconLabel(
                        icon: HvpIcons.personOff,
                        label:
                            '$others học viên chưa được đánh giá Đạt nên chưa có trong danh sách.'),
                ],
              ],
            ),
          ),
        ),
        if (open && listed.any(canRecordAcademy))
          _SaveBar(sessionId: sessionId, entries: entries, onSaved: onSaved),
      ],
    );
  }
}

bool? _passed(AcademyResult? result) => switch (result) {
      AcademyResult.pass => true,
      AcademyResult.fail => false,
      null => null,
    };

/// One learner: name, the two results to pick from, and a note once picked.
class _ResultRow extends StatefulWidget {
  const _ResultRow({
    super.key,
    required this.member,
    required this.draft,
    required this.open,
    required this.enabled,
    required this.onPick,
    required this.onNote,
  });

  final RosterMember member;
  final AcademyDraft? draft;

  /// Whether the session takes results now.
  final bool open;
  final bool enabled;
  final ValueChanged<bool> onPick;
  final ValueChanged<String> onNote;

  @override
  State<_ResultRow> createState() => _ResultRowState();
}

class _ResultRowState extends State<_ResultRow> {
  late final _note = TextEditingController(text: widget.draft?.note ?? '');
  bool _noteOpen = false;

  @override
  void didUpdateWidget(_ResultRow old) {
    super.didUpdateWidget(old);
    // Taking a pick back, or saving it, drops its note.
    if (widget.draft == null && old.draft != null) {
      _note.clear();
      _noteOpen = false;
    }
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    final member = widget.member;
    final draft = widget.draft;
    final stored = member.academyResult;
    final locked = !canRecordAcademy(member);
    final c = context.hvp;
    final selected = draft?.passed ?? _passed(stored);
    final showNote = _noteOpen || (draft?.note.isNotEmpty ?? false);
    return HvpCard(
      // The corner colour says where the learner stands.
      accent: switch (selected) {
        true => c.emerald,
        false => c.red,
        null => c.amber,
      },
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              CornerAvatar(name: member.fullName, url: member.avatarUrl),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(member.fullName,
                        style: t.bodyL,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                    Text(
                      stored == AcademyResult.fail
                          ? 'Đã ghi: Không đạt · chọn Đạt nếu thi lại đạt'
                          : member.memberCode,
                      style: t.caption,
                    ),
                  ],
                ),
              ),
              if (locked) ...<Widget>[
                const SizedBox(width: 8),
                CornerTag(
                    label: 'Đạt',
                    icon: HvpIcons.medal,
                    trailing: HvpIcons.lock,
                    color: c.goldBright,
                    onColor: c.onGold),
              ] else if (!widget.open &&
                  stored == AcademyResult.fail) ...<Widget>[
                const SizedBox(width: 8),
                const StatusChip(
                    label: 'Không đạt',
                    tone: ChipTone.danger,
                    icon: HvpIcons.xCircle),
              ],
            ],
          ),
          if (!locked && widget.open) ...<Widget>[
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: _ResultChoice(
                    result: AcademyResult.pass,
                    selected: selected == true,
                    onTap: widget.enabled ? () => widget.onPick(true) : null,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ResultChoice(
                    result: AcademyResult.fail,
                    selected: selected == false,
                    onTap: widget.enabled ? () => widget.onPick(false) : null,
                  ),
                ),
              ],
            ),
          ],
          if (draft != null && !locked && widget.open) ...<Widget>[
            const SizedBox(height: 8),
            if (!showNote)
              Align(
                alignment: Alignment.centerLeft,
                child: HvpButton.ghost(
                  label: 'Thêm ghi chú',
                  icon: HvpIcons.note,
                  small: true,
                  onPressed: widget.enabled
                      ? () => setState(() => _noteOpen = true)
                      : null,
                ),
              )
            else ...<Widget>[
              HvpTextField(
                label: 'Ghi chú của Coach',
                controller: _note,
                maxLines: 2,
                maxLength: academyNoteLimit,
                enabled: widget.enabled,
                textCapitalization: TextCapitalization.sentences,
                onChanged: widget.onNote,
              ),
              const SizedBox(height: 4),
              Text(
                '${draft.note.length}/$academyNoteLimit ký tự',
                style: t.caption,
                textAlign: TextAlign.end,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Half of the Đạt / Không đạt switch: green or red once picked.
class _ResultChoice extends StatelessWidget {
  const _ResultChoice(
      {required this.result, required this.selected, required this.onTap});

  final AcademyResult result;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final pass = result == AcademyResult.pass;
    final tone = pass ? c.emerald : c.red;
    final color = selected ? (c.isDark ? c.bgDeep : c.surface) : c.textPrimary;
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      child: Material(
        color: selected ? tone : c.surfaceHighest,
        shape: ChamferBorder(
          cut: 8,
          side: BorderSide(color: selected ? tone : c.borderStrong),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: HvpLayout.minTap,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(pass ? HvpIcons.trophy : HvpIcons.retry,
                        size: 18, color: color),
                    const SizedBox(width: 6),
                    Text(result.label,
                        style: context.txt.titleS.copyWith(color: color)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fixed under the list: saves every pick, after one confirmation.
class _SaveBar extends ConsumerStatefulWidget {
  const _SaveBar(
      {required this.sessionId, required this.entries, required this.onSaved});

  final String sessionId;
  final List<AcademyEntry> entries;
  final void Function(AcademyBulkOutcome outcome) onSaved;

  @override
  ConsumerState<_SaveBar> createState() => _SaveBarState();
}

class _SaveBarState extends ConsumerState<_SaveBar> {
  bool _submitted = false;

  Future<void> _save() async {
    setState(() => _submitted = true);
    final entries = widget.entries;
    if (entries.isEmpty || entries.length > academyBatchLimit) return;
    // Both outlive this bar, which is gone if the coach swipes to the other tab.
    final form = ref.read(academyFormProvider(widget.sessionId).notifier);
    final onSaved = widget.onSaved;
    final confirmed = await showConfirmSheet(
      context,
      title: 'Lưu kết quả?',
      message:
          'Ghi kết quả cho ${entries.length} học viên. Đạt là kết quả cuối cùng và được cộng điểm Academy.',
    );
    if (!confirmed) return;
    final outcome = await form.save(entries);
    if (outcome != null) onSaved(outcome);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final form = ref.watch(academyFormProvider(widget.sessionId));
    final count = widget.entries.length;
    final problem = !_submitted
        ? null
        : count == 0
            ? 'Chọn Đạt hoặc Không đạt cho ít nhất một học viên.'
            : count > academyBatchLimit
                ? 'Mỗi lần lưu tối đa $academyBatchLimit học viên.'
                : null;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (problem != null) ...<Widget>[
              IconLabel(
                  icon: HvpIcons.warning, iconColor: c.red, label: problem),
              const SizedBox(height: 8),
            ],
            if (form.error case final error?) ...<Widget>[
              InlineBanner(message: error),
              const SizedBox(height: 8),
            ],
            HvpButton.gold(
              label: form.submitting
                  ? 'Đang xử lý…'
                  : count == 0
                      ? 'Lưu kết quả'
                      : 'Lưu kết quả ($count)',
              icon: HvpIcons.glove,
              expand: true,
              loading: form.submitting,
              onPressed: form.submitting ? null : _save,
            ),
          ],
        ),
      ),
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

/// Tells the coach what happened: a toast when everything went through, else a
/// sheet naming who was skipped or got a warning.
Future<void> showAcademyOutcome(
  BuildContext context,
  AcademyBulkOutcome outcome,
  List<RosterMember> members,
) async {
  final single = outcome.items.length == 1 ? outcome.items.first.outcome : null;
  if (!outcome.needsAttention) {
    HvpToast.success(
      context,
      single != null
          ? academySavedMessage(single)
          : 'Đã ghi ${outcome.recorded} kết quả: ${outcome.passed} đạt, ${outcome.failed} không đạt',
    );
    return;
  }
  final names = <String, String>{
    for (final m in members) m.memberId: m.fullName,
  };
  await showHvpSheet<void>(
    context,
    title: 'Đã ghi ${outcome.recorded}/${outcome.items.length} kết quả',
    builder: (sheetContext) {
      final c = sheetContext.hvp;
      final t = sheetContext.txt;
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            IconLabel(
                icon: HvpIcons.trophy,
                label: '${outcome.passed} đạt, ${outcome.failed} không đạt'),
            const SizedBox(height: 12),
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
              icon: HvpIcons.close,
              expand: true,
              onPressed: () => Navigator.of(sheetContext).pop(),
            ),
          ],
        ),
      );
    },
  );
}
