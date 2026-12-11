import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/widgets/form_focus.dart';
import '../../../../core/widgets/hvp_button.dart';
import '../../../../core/widgets/hvp_filter_chip.dart';
import '../../../../core/widgets/hvp_text_field.dart';
import '../../../../core/widgets/inline_banner.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../domain/academy.dart';
import '../../domain/review.dart';

/// Attendance, completion, attitude and note: the form of one verdict, used
/// for a single learner and for a selection.
class ReviewForm extends StatefulWidget {
  const ReviewForm({
    super.key,
    required this.onSubmit,
    required this.submitLabel,
    this.submitting = false,
    this.error,
    this.canBePresent = true,
    this.attitudeAvailable = true,
    this.quota,
    this.initialPresent = true,
    this.initialPercent,
    this.initialNote,
    this.hint,
  });

  final ValueChanged<ReviewInput> onSubmit;
  final String submitLabel;
  final bool submitting;

  /// Refusal of the last attempt; the typed values stay.
  final String? error;

  /// False for a learner who has not checked in: only "absent" is possible.
  final bool canBePresent;
  final bool attitudeAvailable;

  /// What is left of the coach's attitude grants; null while unknown.
  final AttitudeQuota? quota;
  final bool initialPresent;
  final int? initialPercent;
  final String? initialNote;

  /// Extra explanation above the fields.
  final String? hint;

  @override
  State<ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<ReviewForm> {
  final _form = GlobalKey<FormState>();
  late final _percent =
      TextEditingController(text: widget.initialPercent?.toString() ?? '');
  late final _note = TextEditingController(text: widget.initialNote ?? '');
  final _reason = TextEditingController();
  final _percentFocus = FocusNode();
  final _reasonFocus = FocusNode();
  late bool _present = widget.canBePresent && widget.initialPresent;
  bool _attitude = false;
  bool _submitted = false;

  /// A grant needs the switch on and a grant left.
  bool get _canGrant => widget.quota?.canGrant ?? true;
  bool get _grant => _attitude && _canGrant;

  @override
  void dispose() {
    _percent.dispose();
    _note.dispose();
    _reason.dispose();
    _percentFocus.dispose();
    _reasonFocus.dispose();
    super.dispose();
  }

  String? _percentError() =>
      _present && parsePercent(_percent.text) == null ? percentError : null;

  String? _reasonError() =>
      _present && _grant && _reason.text.trim().isEmpty ? reasonError : null;

  void _submit() {
    setState(() => _submitted = true);
    final valid = _form.currentState!.validate();
    if (!valid) {
      focusFirstInvalid(<(FocusNode, String? Function())>[
        (_percentFocus, _percentError),
        (_reasonFocus, _reasonError),
      ]);
      return;
    }
    // An untouched note is not sent, so it is not overwritten.
    final typed = _note.text.trim();
    final note = typed == (widget.initialNote ?? '') ? null : typed;
    widget.onSubmit(_present
        ? ReviewInput.present(
            completionPercent: parsePercent(_percent.text)!,
            attitudeReason: _grant ? _reason.text.trim() : null,
            note: note,
          )
        : ReviewInput.absent(note: note));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    final hint = widget.hint;
    final error = widget.error;
    return Form(
      key: _form,
      autovalidateMode: _submitted
          ? AutovalidateMode.onUserInteraction
          : AutovalidateMode.disabled,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (hint != null) ...<Widget>[
            InlineBanner(message: hint, tone: ChipTone.info),
            const SizedBox(height: 12),
          ],
          Text('Tham gia buổi tập *', style: t.bodySmall),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: <Widget>[
              if (widget.canBePresent)
                HvpFilterChip(
                  label: 'Có mặt',
                  icon: HvpIcons.checkCircle,
                  selected: _present,
                  onSelected: () => setState(() => _present = true),
                ),
              HvpFilterChip(
                label: 'Vắng mặt',
                icon: HvpIcons.personOff,
                selected: !_present,
                onSelected: () => setState(() => _present = false),
              ),
            ],
          ),
          if (_present) ...<Widget>[
            const SizedBox(height: 12),
            HvpTextField(
              label: '% hoàn thành',
              required: true,
              autofocus: widget.initialPercent == null,
              controller: _percent,
              focusNode: _percentFocus,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              maxLength: ReviewLimits.percentDigits,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
              ],
              helper: 'Đạt ngưỡng hoàn thành mới được cộng DP/Marks.',
              validator: (_) => _percentError(),
            ),
            const SizedBox(height: 4),
            if (widget.attitudeAvailable)
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text('Thưởng điểm thái độ', style: t.bodyL),
                subtitle: Text('Mỗi học viên một lần cho mỗi buổi.',
                    style: t.caption),
                value: _grant,
                onChanged:
                    _canGrant ? (v) => setState(() => _attitude = v) : null,
              ),
            if (widget.attitudeAvailable && widget.quota != null) ...<Widget>[
              InlineBanner(
                message:
                    widget.quota!.exhaustedMessage ?? widget.quota!.summary,
                tone: _canGrant ? ChipTone.info : ChipTone.warning,
              ),
              const SizedBox(height: 8),
            ],
            if (widget.attitudeAvailable && _grant) ...<Widget>[
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: <Widget>[
                  for (final reason in attitudeReasons)
                    HvpFilterChip(
                      label: reason,
                      icon: HvpIcons.lightning,
                      selected: _reason.text == reason,
                      onSelected: () => setState(() => _reason.text = reason),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              HvpTextField(
                label: 'Lý do thưởng',
                required: true,
                controller: _reason,
                focusNode: _reasonFocus,
                maxLength: ReviewLimits.attitudeReason,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
                validator: (_) => _reasonError(),
              ),
            ],
          ],
          const SizedBox(height: 12),
          HvpTextField(
            label: 'Ghi chú của Coach',
            controller: _note,
            maxLines: 3,
            maxLength: ReviewLimits.note,
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: 12),
          if (_present)
            Text('Buổi đã xác nhận Đạt thì không chấm lại được.',
                style: t.caption),
          if (error != null) ...<Widget>[
            const SizedBox(height: 8),
            InlineBanner(message: error),
          ],
          const SizedBox(height: 12),
          HvpButton.gold(
            label: widget.submitting ? 'Đang xử lý…' : widget.submitLabel,
            icon: HvpIcons.check,
            expand: true,
            loading: widget.submitting,
            onPressed: widget.submitting ? null : _submit,
          ),
        ],
      ),
    );
  }
}
