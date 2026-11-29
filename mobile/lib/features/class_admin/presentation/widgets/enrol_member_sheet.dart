import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/design/hvp_layout.dart';
import '../../../../core/widgets/async_body.dart';
import '../../../../core/widgets/hvp_bottom_sheet.dart';
import '../../../../core/widgets/hvp_button.dart';
import '../../../../core/widgets/hvp_text_field.dart';
import '../../../../core/widgets/hvp_toast.dart';
import '../../../../core/widgets/inline_banner.dart';
import '../../../reception_checkin/domain/member_hit.dart';
import '../../../reception_checkin/presentation/reception_providers.dart';
import '../../domain/class_models.dart';
import '../../domain/class_rules.dart';
import '../class_providers.dart';
import 'enrol_result_view.dart';

/// CLS-08: find learners, tick several and enrol them in the class.
Future<void> showEnrolSheet(BuildContext context, String classId) =>
    showHvpSheet<void>(context,
        title: 'Thêm học viên vào lớp',
        builder: (_) => EnrolMemberSheet(classId: classId));

class EnrolMemberSheet extends ConsumerStatefulWidget {
  const EnrolMemberSheet({super.key, required this.classId});

  final String classId;

  @override
  ConsumerState<EnrolMemberSheet> createState() => _EnrolMemberSheetState();
}

class _EnrolMemberSheetState extends ConsumerState<EnrolMemberSheet> {
  final TextEditingController _search = TextEditingController();
  Timer? _debounce;
  String _text = '';

  /// Ticked learners by id; kept while the search changes.
  final Map<String, MemberHit> _picked = <String, MemberHit>{};

  /// Set when someone could not be added: the sheet then reports instead of searching.
  EnrolReport? _report;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(
        () => ref.read(classSubmitProvider.notifier).reset());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _changed(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _text = value.trim());
    });
  }

  Future<void> _submit(ClassSummary summary) async {
    final picked = Map<String, MemberHit>.of(_picked);
    BulkEnrolResult? result;
    final ok = await ref.read(classSubmitProvider.notifier).run(() async {
      result = await ref
          .read(classRepositoryProvider)
          .enrolMany(widget.classId, picked.keys.toList(growable: false));
    });
    if (!mounted) return;
    // A refusal can mean the class changed meanwhile (someone took a seat): read it again either way.
    ref.invalidate(classDetailProvider(widget.classId));
    ref.invalidate(classPageProvider);
    final done = result;
    if (!ok || done == null) return;
    if (done.failed.isEmpty) {
      HvpToast.success(
          context, 'Đã thêm ${done.addedIds.length} học viên vào lớp.');
      Navigator.of(context).pop();
      return;
    }
    setState(() =>
        _report = EnrolReport(summary: summary, picked: picked, result: done));
  }

  void _addMore() {
    ref.read(classSubmitProvider.notifier).reset();
    setState(() {
      _report = null;
      _picked.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    return Material(
      type: MaterialType.transparency,
      child: report != null
          ? EnrolResultView(
              report: report,
              onDone: () => Navigator.of(context).pop(),
              onAddMore: _addMore)
          : Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: AsyncBody<ClassDetail>(
                value: ref.watch(classDetailProvider(widget.classId)),
                onRetry: () =>
                    ref.invalidate(classDetailProvider(widget.classId)),
                builder: (_, detail) => _picker(context, detail),
              ),
            ),
    );
  }

  Widget _picker(BuildContext context, ClassDetail detail) {
    final c = context.hvp;
    final t = context.txt;
    final submit = ref.watch(classSubmitProvider);
    final results = ref.watch(memberSearchProvider(_text));
    final inClass = <String>{for (final m in detail.roster) m.memberId};
    final seats =
        seatsLeft(detail.summary.enrolledCount, detail.summary.capacity);
    final room = math.min(seats ?? enrolBatchMax, enrolBatchMax);
    final full = _picked.length >= room;

    bool selectable(MemberHit m) =>
        !inClass.contains(m.id) && m.status != 'INACTIVE';

    final shown = results.valueOrNull?.items ?? const <MemberHit>[];
    final candidates = shown.where(selectable).toList(growable: false);
    final allTicked = candidates.isNotEmpty &&
        (full || candidates.every((m) => _picked.containsKey(m.id)));

    void toggle(MemberHit m) => setState(() {
          if (_picked.remove(m.id) == null && _picked.length < room) {
            _picked[m.id] = m;
          }
        });

    void toggleAll() => setState(() {
          if (allTicked) {
            for (final m in candidates) {
              _picked.remove(m.id);
            }
            return;
          }
          for (final m in candidates) {
            if (_picked.length >= room) break;
            _picked[m.id] = m;
          }
        });

    final String seatText;
    if (seats == 0) {
      seatText = 'Lớp đã đủ sĩ số';
    } else if (full) {
      seatText = seats != null && seats <= enrolBatchMax
          ? 'Đã chọn đủ số chỗ còn lại ($room)'
          : 'Mỗi lần thêm tối đa $enrolBatchMax học viên';
    } else {
      seatText =
          '${seats == null ? 'Không giới hạn sĩ số' : 'Còn $seats chỗ'} · đã chọn ${_picked.length}';
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        HvpTextField(
            label: 'Tìm học viên',
            hint: 'Tên, số điện thoại hoặc mã học viên',
            prefixIcon: HvpIcons.search,
            controller: _search,
            maxLength: 100,
            onChanged: _changed),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(seatText,
                  style: t.bodySmall
                      .copyWith(color: full ? c.amber : c.textSecondary)),
            ),
            TextButton(
              onPressed: candidates.isEmpty || room == 0 ? null : toggleAll,
              child: Text(allTicked ? 'Bỏ chọn tất cả' : 'Chọn tất cả'),
            ),
          ],
        ),
        if (submit.error != null) ...<Widget>[
          InlineBanner(message: submit.error!),
          const SizedBox(height: 8),
        ],
        Flexible(
          child: AsyncBody<MemberSearchResult>(
            value: results,
            onRetry: () => ref.invalidate(memberSearchProvider(_text)),
            builder: (_, r) => r.items.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                        _text.isEmpty
                            ? 'Chưa có học viên.'
                            : 'Không tìm thấy học viên.',
                        style: t.bodySmall))
                : ListView(shrinkWrap: true, children: <Widget>[
                    for (final m in r.items)
                      _MemberRow(
                        member: m,
                        selected: _picked.containsKey(m.id),
                        note: inClass.contains(m.id)
                            ? 'Đã trong lớp'
                            : (m.status == 'INACTIVE'
                                ? 'Ngừng hoạt động'
                                : null),
                        onTap: !submit.submitting &&
                                selectable(m) &&
                                (_picked.containsKey(m.id) || !full)
                            ? () => toggle(m)
                            : null,
                      ),
                    if (r.hasMoreThanShown)
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                            'Đang hiện ${r.items.length}/${r.total} học viên. Gõ thêm để thu hẹp.',
                            style: t.caption),
                      ),
                  ]),
          ),
        ),
        const SizedBox(height: 12),
        HvpButton.primary(
          label: _picked.isEmpty
              ? 'Chọn học viên'
              : 'Thêm ${_picked.length} học viên',
          expand: true,
          loading: submit.submitting,
          onPressed: _picked.isEmpty ? null : () => _submit(detail.summary),
        ),
      ],
    );
  }
}

/// One search result with its tick box. [onTap] null = cannot be (un)ticked; [note] says why when it never can.
class _MemberRow extends StatelessWidget {
  const _MemberRow(
      {required this.member,
      required this.selected,
      required this.note,
      required this.onTap});

  final MemberHit member;
  final bool selected;
  final String? note;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Opacity(
        opacity: onTap == null ? 0.55 : 1,
        child: Semantics(
          button: true,
          checked: selected,
          enabled: onTap != null,
          child: Material(
            color: selected ? c.goldSoft : c.surfaceHigh,
            shape: Border.all(color: selected ? c.gold : c.border),
            child: InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints:
                    const BoxConstraints(minHeight: HvpLayout.minTap + 8),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        selected || note == 'Đã trong lớp'
                            ? HvpIcons.boxOn
                            : HvpIcons.boxOff,
                        color: selected ? c.gold : c.textMuted,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(member.fullName,
                                style: t.bodyL,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis),
                            Text(
                                '${member.memberCode}${member.phone == null ? '' : ' · ${member.phone}'}',
                                style: t.bodySmall),
                          ],
                        ),
                      ),
                      if (note != null) ...<Widget>[
                        const SizedBox(width: 8),
                        Text(note!, style: t.caption),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
