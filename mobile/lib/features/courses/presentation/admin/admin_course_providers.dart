import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/network_providers.dart';
import '../../data/course_admin_repository_impl.dart';
import '../../domain/course_admin_repository.dart';
import '../course_providers.dart';

final courseAdminRepositoryProvider = Provider<CourseAdminRepository>(
    (ref) => CourseAdminRepositoryImpl(ref.watch(apiClientProvider)));

/// After a lesson changed: the course list (lesson count), the course screen and
/// the lesson itself are fetched again, so the student screens and the class
/// lesson plan never show stale data either.
void refreshCourseData(WidgetRef ref, String courseId, {int? lessonNo}) {
  ref.invalidate(coursesProvider);
  ref.invalidate(courseDetailProvider(courseId));
  if (lessonNo != null) {
    ref.invalidate(lessonProvider((courseId: courseId, lessonNo: lessonNo)));
  }
}
