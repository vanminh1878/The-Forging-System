import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/core/config/app_config.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/core/network/api_client.dart';
import 'package:hvp_forging/core/network/dio_factory.dart';
import 'package:hvp_forging/core/storage/token_store.dart';
import 'package:hvp_forging/features/courses/data/course_admin_repository_impl.dart';
import 'package:hvp_forging/features/courses/domain/lesson_input.dart';

import '../../helpers/scripted_adapter.dart';

CourseAdminRepositoryImpl _repo(ScriptedAdapter adapter) {
  final dio = createApiDio(
    config: const AppConfig(
        apiBaseUrl: 'http://test.local/api/v1', tenantCode: 'hvp'),
    tokens: MemoryTokenStore(const StoredTokens(
        accessToken: 'admin-token', refreshToken: 'refresh')),
  );
  dio.httpClientAdapter = adapter;
  return CourseAdminRepositoryImpl(ApiClient(dio));
}

void main() {
  const courseId = '11111111-1111-4111-8111-111111111111';

  test(
      'CAT-06 createLesson POSTs the lesson to the admin route and returns its number',
      () async {
    final adapter = ScriptedAdapter((request) =>
        okEnvelope(<String, dynamic>{'id': 'l1', 'lessonNo': 37}, status: 201));
    final number = await _repo(adapter).createLesson(
      courseId,
      const LessonInput(
          title: 'Bonus',
          weekNo: 12,
          content: <String, dynamic>{
            'drills': <String>['a']
          },
          isAdvanced: true),
    );
    final request = adapter.requests.single;
    expect(number, 37);
    expect(request.method, 'POST');
    expect(request.path, '/admin/courses/$courseId/lessons');
    expect(request.data, <String, dynamic>{
      'title': 'Bonus',
      'weekNo': 12,
      'content': <String, dynamic>{
        'drills': <String>['a']
      },
      'isAssessment': false,
      'isGraduation': false,
      'isAdvanced': true,
    });
    expect(request.headers['Authorization'], 'Bearer admin-token');
  });

  test('createLesson sends the number only when the admin picked it', () async {
    final adapter = ScriptedAdapter(
        (request) => okEnvelope(<String, dynamic>{'lessonNo': 2}, status: 201));
    await _repo(adapter)
        .createLesson(courseId, const LessonInput(title: 'x', lessonNo: 2));
    expect((adapter.requests.single.data as Map)['lessonNo'], 2);
  });

  test('updateLesson PATCHes only the given fields, null clears one', () async {
    final adapter = ScriptedAdapter(
        (request) => okEnvelope(<String, dynamic>{'lessonNo': 5}));
    await _repo(adapter).updateLesson(
      courseId,
      5,
      const LessonPatch(<String, dynamic>{'title': 'Mới', 'subtitle': null}),
    );
    final request = adapter.requests.single;
    expect(request.method, 'PATCH');
    expect(request.path, '/admin/courses/$courseId/lessons/5');
    expect(request.data, <String, dynamic>{'title': 'Mới', 'subtitle': null});
  });

  test('deleteLesson sends DELETE and accepts 204 without a body', () async {
    final adapter = ScriptedAdapter((request) => _noContent());
    await _repo(adapter).deleteLesson(courseId, 7);
    final request = adapter.requests.single;
    expect(request.method, 'DELETE');
    expect(request.path, '/admin/courses/$courseId/lessons/7');
  });

  test('backend errors surface as ApiException with the stable code', () async {
    final conflict = ScriptedAdapter((r) => errorEnvelope(
        409, 'LESSON_EXISTS', 'Bài học số 1 đã tồn tại trong khóa này.'));
    await expectLater(
      _repo(conflict)
          .createLesson(courseId, const LessonInput(title: 'x', lessonNo: 1)),
      throwsA(isA<ApiException>()
          .having((e) => e.code, 'code', 'LESSON_EXISTS')
          .having((e) => e.statusCode, 'status', 409)),
    );

    final forbidden = ScriptedAdapter(
        (r) => errorEnvelope(403, 'FORBIDDEN', 'Không có quyền.'));
    await expectLater(
      _repo(forbidden).deleteLesson(courseId, 1),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 403)),
    );

    final missing = ScriptedAdapter(
        (r) => errorEnvelope(404, 'NOT_FOUND', 'Không tìm thấy bài học.'));
    await expectLater(
      _repo(missing).updateLesson(
          courseId, 999, const LessonPatch(<String, dynamic>{'title': 'x'})),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 404)),
    );
  });
}

/// An empty 204 response, like the backend's `noContent()`.
ResponseBody _noContent() => ResponseBody.fromString('', 204);
