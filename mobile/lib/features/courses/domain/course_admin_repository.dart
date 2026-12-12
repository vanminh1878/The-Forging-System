import 'lesson_input.dart';

/// Admin lesson management (`/admin/courses/...`, admins only).
abstract interface class CourseAdminRepository {
  /// Adds a lesson and returns the number it got. Re-using the number of a deleted
  /// lesson revives that row; a live number is refused with `LESSON_EXISTS`.
  Future<int> createLesson(String courseId, LessonInput input);

  Future<void> updateLesson(String courseId, int lessonNo, LessonPatch patch);

  /// Soft delete: learners stop seeing the lesson, the row and its number stay.
  Future<void> deleteLesson(String courseId, int lessonNo);
}
