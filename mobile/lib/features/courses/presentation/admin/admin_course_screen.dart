import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_paths.dart';
import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/design/hvp_layout.dart';
import '../../../../core/error/error_mapper.dart';
import '../../../../core/widgets/async_body.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/hvp_app_bar.dart';
import '../../../../core/widgets/hvp_button.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/hvp_toast.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../domain/course.dart';
import '../course_providers.dart';
import 'admin_course_providers.dart';

/// CAT-05 / CAT-06: the lessons of one course for an admin (advanced lessons included),
/// grouped by week, with add, edit and soft delete.
class AdminCourseScreen extends ConsumerStatefulWidget {
  const AdminCourseScreen({super.key, required this.courseId});

  final String courseId;

  @override
  ConsumerState<AdminCourseScreen> createState() => _AdminCourseScreenState();
}

enum _LessonAction { edit, delete }

class _AdminCourseScreenState extends ConsumerState<AdminCourseScreen> {
  /// Blocks a second delete while one is in flight.
  bool _busy = false;

  void _add() => context.push(AdminPaths.lessonCreate(widget.courseId));

  void _edit(LessonSummary lesson) =>
      context.push(AdminPaths.lessonEdit(widget.courseId, lesson.lessonNo));

  Future<void> _delete(LessonSummary lesson) async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _DeleteLessonDialog(lesson: lesson),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(courseAdminRepositoryProvider)
          .deleteLesson(widget.courseId, lesson.lessonNo);
      refreshCourseData(ref, widget.courseId, lessonNo: lesson.lessonNo);
      if (mounted) HvpToast.success(context, 'Đã xóa bài ${lesson.lessonNo}.');
    } catch (e) {
      if (mounted) HvpToast.error(context, errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(courseDetailProvider(widget.courseId));
    return Scaffold(
      appBar: const HvpAppBar(
          title: 'Giáo án khóa học', titleIcon: HvpIcons.lesson),
      body: AsyncBody<CourseDetail>(
        value: detail,
        onRetry: () => ref.invalidate(courseDetailProvider(widget.courseId)),
        builder: (context, data) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(courseDetailProvider(widget.courseId));
            await ref.read(courseDetailProvider(widget.courseId).future);
          },
          child: data.lessons.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: <Widget>[
                    EmptyState(
                      icon: HvpIcons.lesson,
                      title: 'Khóa học chưa có bài học',
                      message: 'Thêm bài học đầu tiên cho ${data.course.name}.',
                      actionLabel: 'Thêm bài học',
                      onAction: _add,
                    ),
                  ],
                )
              : ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                      16, 12, 16, HvpLayout.navClearance),
                  children: <Widget>[
                    _Header(
                        course: data.course,
                        lessonCount: data.lessons.length,
                        onAdd: _busy ? null : _add),
                    for (final week in data.lessonsByWeek.entries) ...<Widget>[
                      Padding(
                        padding: const EdgeInsets.only(top: 18, bottom: 8),
                        child: Text(
                            week.key == 0
                                ? 'Chưa xếp tuần'
                                : 'Tuần ${week.key}',
                            style: context.txt.titleS),
                      ),
                      for (final lesson in week.value)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _AdminLessonTile(
                            lesson: lesson,
                            enabled: !_busy,
                            onEdit: () => _edit(lesson),
                            onDelete: () => _delete(lesson),
                          ),
                        ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(
      {required this.course, required this.lessonCount, required this.onAdd});

  final Course course;
  final int lessonCount;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    return HvpCard(
      highlighted: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(course.name, style: t.titleL),
          const SizedBox(height: 6),
          IconLabel(
            icon: HvpIcons.lesson,
            label: '${course.durationWeeks} tuần · $lessonCount bài',
            style: t.caption,
          ),
          const SizedBox(height: 12),
          HvpButton.primary(
              label: 'Thêm bài học',
              icon: HvpIcons.lesson,
              small: true,
              onPressed: onAdd),
        ],
      ),
    );
  }
}

class _AdminLessonTile extends StatelessWidget {
  const _AdminLessonTile({
    required this.lesson,
    required this.enabled,
    required this.onEdit,
    required this.onDelete,
  });

  final LessonSummary lesson;
  final bool enabled;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    return HvpCard(
      semanticLabel: 'Bài ${lesson.lessonNo}: ${lesson.title}',
      padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
      onTap: enabled ? onEdit : null,
      child: Row(
        children: <Widget>[
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.surfaceHigh,
              border: Border.all(color: c.border),
            ),
            child: Text('${lesson.lessonNo}',
                style: t.labelStrong.copyWith(color: c.textSecondary)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(lesson.title,
                    style: t.titleS,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
                if (lesson.subtitle != null) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(lesson.subtitle!,
                      style: t.caption,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                ],
                if (_chips.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: _chips),
                ],
              ],
            ),
          ),
          PopupMenuButton<_LessonAction>(
            tooltip: 'Thao tác với bài ${lesson.lessonNo}',
            enabled: enabled,
            icon: Icon(HvpIcons.more, color: c.textMuted),
            constraints: const BoxConstraints(
                minWidth: HvpLayout.minTap, minHeight: HvpLayout.minTap),
            onSelected: (action) => switch (action) {
              _LessonAction.edit => onEdit(),
              _LessonAction.delete => onDelete(),
            },
            itemBuilder: (_) => <PopupMenuEntry<_LessonAction>>[
              PopupMenuItem<_LessonAction>(
                value: _LessonAction.edit,
                child: IconLabel(
                    icon: HvpIcons.pencil, label: 'Sửa bài học', style: t.body),
              ),
              PopupMenuItem<_LessonAction>(
                value: _LessonAction.delete,
                child: IconLabel(
                  icon: HvpIcons.trash,
                  label: 'Xóa bài học',
                  style: t.body.copyWith(color: c.red),
                  iconColor: c.red,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> get _chips => <Widget>[
        if (lesson.isAssessment)
          const StatusChip(
              label: 'Kiểm tra', tone: ChipTone.info, icon: HvpIcons.exam),
        if (lesson.isGraduation)
          const StatusChip(
              label: 'Tốt nghiệp',
              tone: ChipTone.warning,
              icon: HvpIcons.crown),
        if (lesson.isAdvanced)
          const StatusChip(label: 'Nâng cao', icon: HvpIcons.star),
      ];
}

/// Red confirmation: says what a soft delete does, since it cannot be undone from the app.
class _DeleteLessonDialog extends StatelessWidget {
  const _DeleteLessonDialog({required this.lesson});

  final LessonSummary lesson;

  @override
  Widget build(BuildContext context) {
    final t = context.txt;
    return AlertDialog(
      title: Text('Xóa bài ${lesson.lessonNo}?', style: t.titleM),
      content: Text(
        '"${lesson.title}" sẽ biến mất khỏi giáo án của học viên và huấn luyện viên. '
        'Lịch sử các buổi đã học vẫn được giữ, và số bài ${lesson.lessonNo} vẫn được giữ chỗ: '
        'muốn khôi phục, hãy thêm lại bài với đúng số này.',
        style: t.body,
      ),
      actions: <Widget>[
        HvpButton.secondary(
            label: 'Hủy',
            small: true,
            onPressed: () => Navigator.of(context).pop(false)),
        HvpButton.danger(
            label: 'Xóa bài học',
            icon: HvpIcons.trash,
            small: true,
            onPressed: () => Navigator.of(context).pop(true)),
      ],
    );
  }
}
