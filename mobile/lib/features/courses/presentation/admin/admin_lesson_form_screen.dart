import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/design/hvp_layout.dart';
import '../../../../core/error/api_exception.dart';
import '../../../../core/error/error_mapper.dart';
import '../../../../core/widgets/async_body.dart';
import '../../../../core/widgets/form_focus.dart';
import '../../../../core/widgets/hvp_app_bar.dart';
import '../../../../core/widgets/hvp_button.dart';
import '../../../../core/widgets/hvp_text_field.dart';
import '../../../../core/widgets/hvp_toast.dart';
import '../../../../core/widgets/inline_banner.dart';
import '../../domain/course.dart';
import '../../domain/lesson_input.dart';
import '../../domain/lesson_rules.dart';
import '../course_providers.dart';
import 'admin_course_providers.dart';

/// CAT-06: add (no [lessonNo]) or edit (with [lessonNo]) one lesson of a course.
class AdminLessonFormScreen extends ConsumerWidget {
  const AdminLessonFormScreen(
      {super.key, required this.courseId, this.lessonNo});

  final String courseId;
  final int? lessonNo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final number = lessonNo;
    return Scaffold(
      appBar: HvpAppBar(
        title: number == null ? 'Thêm bài học' : 'Sửa bài học',
        titleIcon: HvpIcons.lesson,
      ),
      body: number == null
          ? _LessonForm(courseId: courseId)
          : AsyncBody<Lesson>(
              value: ref.watch(
                  lessonProvider((courseId: courseId, lessonNo: number))),
              onRetry: () => ref.invalidate(
                  lessonProvider((courseId: courseId, lessonNo: number))),
              builder: (_, lesson) =>
                  _LessonForm(courseId: courseId, initial: lesson),
            ),
    );
  }
}

class _LessonForm extends ConsumerStatefulWidget {
  const _LessonForm({required this.courseId, this.initial});

  final String courseId;
  final Lesson? initial;

  @override
  ConsumerState<_LessonForm> createState() => _LessonFormState();
}

class _LessonFormState extends ConsumerState<_LessonForm> {
  final _form = GlobalKey<FormState>();

  late final _title =
      TextEditingController(text: widget.initial?.summary.title ?? '');
  late final _subtitle =
      TextEditingController(text: widget.initial?.summary.subtitle ?? '');
  late final _week = TextEditingController(
      text: widget.initial?.summary.weekNo?.toString() ?? '');
  late final _objectives =
      TextEditingController(text: widget.initial?.objectives ?? '');
  late final _drills = TextEditingController(text: _initialDrills.join('\n'));
  final _lessonNo = TextEditingController();

  final _titleNode = FocusNode();
  final _lessonNoNode = FocusNode();
  final _subtitleNode = FocusNode();
  final _weekNode = FocusNode();
  final _objectivesNode = FocusNode();
  final _drillsNode = FocusNode();

  late bool _isAssessment = widget.initial?.summary.isAssessment ?? false;
  late bool _isGraduation = widget.initial?.summary.isGraduation ?? false;
  late bool _isAdvanced = widget.initial?.summary.isAdvanced ?? false;

  /// Create only: let the backend take the next free number.
  bool _autoNumber = true;

  bool _saving = false;
  bool _submitted = false;
  String? _error;

  /// `LESSON_EXISTS` from the backend, shown under the number until it is edited.
  String? _lessonNoError;
  final Set<FocusNode> _touched = <FocusNode>{};
  late final List<FocusNode> _nodes = <FocusNode>[
    _titleNode,
    _lessonNoNode,
    _subtitleNode,
    _weekNode,
    _objectivesNode,
    _drillsNode
  ];

  bool get _editing => widget.initial != null;

  List<String> get _initialDrills => widget.initial == null
      ? const <String>[]
      : drillsOf(widget.initial!.content);

  @override
  void initState() {
    super.initState();
    for (final node in _nodes) {
      node.addListener(() => _onFocusChange(node));
    }
  }

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    for (final controller in <TextEditingController>[
      _title,
      _subtitle,
      _week,
      _objectives,
      _drills,
      _lessonNo
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Errors appear when a field loses focus (or on submit), not while it is typed in for the first time.
  void _onFocusChange(FocusNode node) {
    if (node.hasFocus) return;
    _touched.add(node);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _form.currentState?.validate();
    });
  }

  String? Function(String?) _gate(
          FocusNode node, String? Function(String?) validator) =>
      (value) =>
          (_submitted || _touched.contains(node)) ? validator(value) : null;

  String? _validateLessonNo(String? value) =>
      _lessonNoError ?? validateLessonNo(value);

  LessonInput _input() {
    final base = widget.initial?.content ?? const <String, dynamic>{};
    final drills = parseDrills(_drills.text);
    // Untouched drills keep the stored content byte for byte (odd shapes included).
    final content = listEquals(drills, _initialDrills)
        ? (base.isEmpty ? null : base)
        : contentWithDrills(base, drills);
    return LessonInput(
      title: _title.text.trim(),
      subtitle: nullIfBlank(_subtitle.text),
      weekNo: int.tryParse(_week.text.trim()),
      objectives: nullIfBlank(_objectives.text),
      content: content,
      isAssessment: _isAssessment,
      isGraduation: _isGraduation,
      isAdvanced: _isAdvanced,
      lessonNo: !_editing && !_autoNumber
          ? int.tryParse(_lessonNo.text.trim())
          : null,
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _submitted = true;
      _error = null;
    });
    _form.currentState?.validate();
    final checks = <(FocusNode, String? Function())>[
      (_titleNode, () => validateLessonTitle(_title.text)),
      if (!_editing && !_autoNumber)
        (_lessonNoNode, () => _validateLessonNo(_lessonNo.text)),
      (_subtitleNode, () => validateLessonSubtitle(_subtitle.text)),
      (_weekNode, () => validateLessonWeek(_week.text)),
      (_objectivesNode, () => validateLessonObjectives(_objectives.text)),
      (_drillsNode, () => validateLessonDrills(_drills.text)),
    ];
    if (!focusFirstInvalid(checks)) {
      // Focusing alone does not scroll when that field already has the focus.
      final field = checks.firstWhere((c) => c.$2() != null).$1.context;
      if (field != null) {
        await Scrollable.ensureVisible(field,
            alignment: 0.1, duration: const Duration(milliseconds: 200));
      }
      return;
    }

    final input = _input();
    final repository = ref.read(courseAdminRepositoryProvider);
    LessonPatch? patch;
    if (_editing) {
      patch = lessonPatch(widget.initial!, input);
      if (patch.isEmpty) {
        HvpToast.show(context, 'Chưa có thay đổi nào để lưu.');
        context.pop();
        return;
      }
    }
    setState(() => _saving = true);
    try {
      final int number;
      if (patch != null) {
        number = widget.initial!.summary.lessonNo;
        await repository.updateLesson(widget.courseId, number, patch);
      } else {
        number = await repository.createLesson(widget.courseId, input);
      }
      refreshCourseData(ref, widget.courseId, lessonNo: number);
      if (!mounted) return;
      HvpToast.success(
          context, _editing ? 'Đã lưu bài $number.' : 'Đã thêm bài $number.');
      context.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      if (e is ApiException && e.code == 'LESSON_EXISTS' && !_autoNumber) {
        setState(() => _lessonNoError = e.message);
        _form.currentState?.validate();
        _lessonNoNode.requestFocus();
      } else {
        setState(() => _error = errorMessage(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    return Form(
      key: _form,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      // Not a ListView: it drops fields scrolled out of view, and a dropped
      // field is neither validated nor able to take focus on submit.
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, HvpLayout.navClearance),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (_error != null) ...<Widget>[
              InlineBanner(message: _error!),
              const SizedBox(height: 12),
            ],
            HvpTextField(
              label: 'Tên bài học',
              required: true,
              controller: _title,
              focusNode: _titleNode,
              autofocus: true,
              maxLength: LessonLimits.titleMax,
              enabled: !_saving,
              textInputAction: TextInputAction.next,
              onSubmitted: (_) => _subtitleNode.requestFocus(),
              validator: _gate(_titleNode, validateLessonTitle),
            ),
            const SizedBox(height: 14),
            if (_editing)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(
                    'Số bài: ${widget.initial!.summary.lessonNo} (không thể đổi)',
                    style: t.bodySmall),
              )
            else ...<Widget>[
              Material(
                type: MaterialType.transparency,
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Tự đánh số tiếp theo', style: t.body),
                  subtitle: Text(
                      'Tắt để chọn số bài, ví dụ khôi phục số của một bài đã xóa.',
                      style: t.caption),
                  value: _autoNumber,
                  activeThumbColor: context.hvp.gold,
                  onChanged:
                      _saving ? null : (v) => setState(() => _autoNumber = v),
                ),
              ),
              if (!_autoNumber) ...<Widget>[
                HvpTextField(
                  label: 'Số bài',
                  required: true,
                  controller: _lessonNo,
                  focusNode: _lessonNoNode,
                  maxLength: 3,
                  enabled: !_saving,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly
                  ],
                  textInputAction: TextInputAction.next,
                  onChanged: (_) {
                    if (_lessonNoError != null) {
                      setState(() => _lessonNoError = null);
                    }
                  },
                  validator: _gate(_lessonNoNode, _validateLessonNo),
                ),
                const SizedBox(height: 14),
              ],
            ],
            HvpTextField(
              label: 'Phụ đề',
              controller: _subtitle,
              focusNode: _subtitleNode,
              maxLength: LessonLimits.subtitleMax,
              enabled: !_saving,
              textInputAction: TextInputAction.next,
              validator: _gate(_subtitleNode, validateLessonSubtitle),
            ),
            const SizedBox(height: 14),
            HvpTextField(
              label: 'Tuần',
              helper:
                  'Từ ${LessonLimits.weekMin} đến ${LessonLimits.weekMax}. Bỏ trống nếu chưa xếp tuần.',
              controller: _week,
              focusNode: _weekNode,
              maxLength: 2,
              enabled: !_saving,
              keyboardType: TextInputType.number,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly
              ],
              textInputAction: TextInputAction.next,
              validator: _gate(_weekNode, validateLessonWeek),
            ),
            const SizedBox(height: 14),
            HvpTextField(
              label: 'Mục tiêu',
              controller: _objectives,
              focusNode: _objectivesNode,
              maxLength: LessonLimits.objectivesMax,
              maxLines: 4,
              enabled: !_saving,
              keyboardType: TextInputType.multiline,
              validator: _gate(_objectivesNode, validateLessonObjectives),
            ),
            const SizedBox(height: 14),
            HvpTextField(
              label: 'Giáo án buổi tập',
              helper: 'Mỗi dòng là một bước của buổi tập.',
              controller: _drills,
              focusNode: _drillsNode,
              maxLength: LessonLimits.drillsMax,
              maxLines: 8,
              enabled: !_saving,
              keyboardType: TextInputType.multiline,
              validator: _gate(_drillsNode, validateLessonDrills),
            ),
            const SizedBox(height: 8),
            _SwitchRow(
              label: 'Bài kiểm tra',
              value: _isAssessment,
              onChanged:
                  _saving ? null : (v) => setState(() => _isAssessment = v),
            ),
            _SwitchRow(
              label: 'Bài tốt nghiệp',
              value: _isGraduation,
              onChanged:
                  _saving ? null : (v) => setState(() => _isGraduation = v),
            ),
            _SwitchRow(
              label: 'Bài nâng cao',
              hint: 'Ẩn với học viên đang học gói 1 tháng.',
              value: _isAdvanced,
              onChanged:
                  _saving ? null : (v) => setState(() => _isAdvanced = v),
            ),
            const SizedBox(height: 20),
            HvpButton.primary(
              label: _saving
                  ? 'Đang xử lý…'
                  : (_editing ? 'Lưu thay đổi' : 'Thêm bài học'),
              expand: true,
              loading: _saving,
              onPressed: _saving ? null : _save,
            ),
            const SizedBox(height: 10),
            HvpButton.secondary(
              label: 'Hủy',
              expand: true,
              onPressed: _saving ? null : () => context.pop(),
            ),
          ],
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow(
      {required this.label,
      required this.value,
      required this.onChanged,
      this.hint});

  final String label;
  final String? hint;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    return Material(
      type: MaterialType.transparency,
      child: SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label, style: t.body),
        subtitle: hint == null ? null : Text(hint!, style: t.caption),
        value: value,
        activeThumbColor: context.hvp.gold,
        onChanged: onChanged,
      ),
    );
  }
}
