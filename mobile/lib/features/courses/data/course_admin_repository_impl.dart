import '../../../core/network/api_client.dart';
import '../../../core/utils/json_utils.dart';
import '../domain/course_admin_repository.dart';
import '../domain/lesson_input.dart';

class CourseAdminRepositoryImpl implements CourseAdminRepository {
  CourseAdminRepositoryImpl(this.api);

  final ApiClient api;

  @override
  Future<int> createLesson(String courseId, LessonInput input) async {
    final response = await api.post('/admin/courses/$courseId/lessons',
        body: input.toCreateJson());
    return intOf(response.dataMap, 'lessonNo', input.lessonNo ?? 0);
  }

  @override
  Future<void> updateLesson(
      String courseId, int lessonNo, LessonPatch patch) async {
    await api.patch('/admin/courses/$courseId/lessons/$lessonNo',
        body: patch.fields);
  }

  @override
  Future<void> deleteLesson(String courseId, int lessonNo) async {
    await api.delete('/admin/courses/$courseId/lessons/$lessonNo');
  }
}
