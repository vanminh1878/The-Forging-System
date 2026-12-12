import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_paths.dart';
import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/design/hvp_layout.dart';
import '../../../../core/widgets/async_body.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/hvp_card.dart';
import '../../../../core/widgets/icon_label.dart';
import '../../domain/course.dart';
import '../course_providers.dart';

/// CAT-05: admin "Giáo án" section of the Đào tạo tab: the courses (BOOK I..V),
/// each opening its lesson list. Body only (the shell provides the app bar).
class AdminCoursesTab extends ConsumerWidget {
  const AdminCoursesTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncBody<List<Course>>(
      value: ref.watch(coursesProvider),
      onRetry: () => ref.invalidate(coursesProvider),
      builder: (context, courses) => RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(coursesProvider);
          await ref.read(coursesProvider.future);
        },
        child: courses.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const <Widget>[
                  EmptyState(
                    icon: HvpIcons.book,
                    title: 'Chưa có khóa học',
                    message: 'Khóa học và giáo án sẽ xuất hiện ở đây.',
                  ),
                ],
              )
            : ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                    16, 12, 16, HvpLayout.navClearance),
                itemCount: courses.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, i) =>
                    _AdminCourseCard(course: courses[i]),
              ),
      ),
    );
  }
}

class _AdminCourseCard extends StatelessWidget {
  const _AdminCourseCard({required this.course});

  final Course course;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    return HvpCard(
      semanticLabel: 'Khóa ${course.name}, ${course.totalLessons} bài',
      onTap: () => context.push(AdminPaths.course(course.id)),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(course.name, style: t.titleM),
                if (course.description != null) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(course.description!,
                      style: t.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                ],
                const SizedBox(height: 8),
                IconLabel(
                  icon: HvpIcons.lesson,
                  label:
                      '${course.durationWeeks} tuần · ${course.totalLessons} bài',
                  style: t.caption,
                ),
              ],
            ),
          ),
          Icon(HvpIcons.caretRight, color: c.textMuted),
        ],
      ),
    );
  }
}
