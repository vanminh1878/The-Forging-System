import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hvp_forging/app/route_paths.dart';
import 'package:hvp_forging/core/design/hvp_text_styles.dart';
import 'package:hvp_forging/core/design/hvp_theme.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/core/widgets/entrance.dart';
import 'package:hvp_forging/core/widgets/hvp_button.dart';
import 'package:hvp_forging/core/widgets/hvp_text_field.dart';
import 'package:hvp_forging/features/auth/presentation/providers/auth_controller.dart';
import 'package:hvp_forging/features/courses/domain/course.dart';
import 'package:hvp_forging/features/courses/domain/course_admin_repository.dart';
import 'package:hvp_forging/features/courses/domain/lesson_input.dart';
import 'package:hvp_forging/features/courses/presentation/admin/admin_course_providers.dart';
import 'package:hvp_forging/features/courses/presentation/admin/admin_course_screen.dart';
import 'package:hvp_forging/features/courses/presentation/admin/admin_courses_tab.dart';
import 'package:hvp_forging/features/courses/presentation/admin/admin_lesson_form_screen.dart';
import 'package:hvp_forging/features/courses/presentation/course_providers.dart';

import '../../helpers/test_harness.dart';

const _course = Course(
  id: 'c1',
  code: 'FOUNDATION',
  name: 'FOUNDATION',
  durationWeeks: 12,
  totalLessons: 3,
  description: 'Nền tảng bộ pháp.',
  progress:
      CourseProgress(status: CourseStatus.notStarted, lessonsCompleted: 0),
);

LessonSummary _s(int no, int? week, String title,
        {String? subtitle, bool assessment = false, bool advanced = false}) =>
    LessonSummary(
      lessonNo: no,
      weekNo: week,
      title: title,
      subtitle: subtitle,
      isAssessment: assessment,
      isGraduation: false,
      isAdvanced: advanced,
    );

/// Staff view of the courses: no progress, advanced lessons included.
class FakeCourses implements CourseRepository {
  FakeCourses(
      {List<Course>? courses, List<LessonSummary>? lessons, this.fail = false})
      : courses_ = courses ?? <Course>[_course],
        lessons = lessons ??
            <LessonSummary>[
              _s(1, 1, 'JAB (1)'),
              _s(2, 1, 'CROSS (1)',
                  subtitle: 'Kiểm tra tuần', assessment: true),
              _s(3, 2, 'HOOK (1)', advanced: true),
            ];

  final List<Course> courses_;
  final List<LessonSummary> lessons;
  final bool fail;

  @override
  Future<List<Course>> courses() async {
    if (fail) {
      throw const ApiException(
          code: 'UNKNOWN', message: 'Không tải được khóa học.');
    }
    return courses_;
  }

  @override
  Future<CourseDetail> course(String courseId) async {
    if (fail) {
      throw const ApiException(
          code: 'UNKNOWN', message: 'Không tải được khóa học.');
    }
    return CourseDetail(
        course: _course, lessons: List<LessonSummary>.of(lessons));
  }

  @override
  Future<Lesson> lesson(String courseId, int lessonNo) async => Lesson(
        courseId: courseId,
        summary: LessonSummary(
          lessonNo: lessonNo,
          weekNo: 1,
          title: 'JAB (1)',
          subtitle: 'Tuần 1',
          isAssessment: false,
          isGraduation: false,
          isAdvanced: false,
        ),
        objectives: 'Mục tiêu cũ',
        content: const <String, dynamic>{
          'drills': <String>['Khởi động', 'Đấm bao'],
          'equipmentNotes': 'Găng 12oz.',
        },
      );
}

/// Records every call; [gate] holds the call open, [error] makes it fail.
class FakeAdmin implements CourseAdminRepository {
  final List<String> calls = <String>[];
  LessonInput? created;
  LessonPatch? patched;
  Completer<void>? gate;
  ApiException? error;
  int nextNo = 4;

  Future<void> _run(String call) async {
    calls.add(call);
    await gate?.future;
    if (error != null) throw error!;
  }

  @override
  Future<int> createLesson(String courseId, LessonInput input) async {
    created = input;
    await _run('create $courseId');
    return input.lessonNo ?? nextNo;
  }

  @override
  Future<void> updateLesson(
      String courseId, int lessonNo, LessonPatch patch) async {
    patched = patch;
    await _run('update $courseId/$lessonNo');
  }

  @override
  Future<void> deleteLesson(String courseId, int lessonNo) =>
      _run('delete $courseId/$lessonNo');
}

/// Pumps [initial] inside a router that also knows the admin course routes, so
/// `push` / `pop` behave like in the app. The surface is tall so a whole form is built.
Future<void> _pump(
  WidgetTester tester, {
  required Widget initial,
  FakeCourses? courses,
  FakeAdmin? admin,
  String? push,
}) async {
  HvpFonts.useGoogleFonts = false;
  hvpEntranceEnabled = false;
  usePhoneSurface(tester);
  tester.view.physicalSize = const Size(390 * 3, 1700 * 3);
  final router = GoRouter(routes: <RouteBase>[
    GoRoute(path: '/', builder: (_, __) => Scaffold(body: initial)),
    GoRoute(
      path: AdminPaths.coursePattern,
      builder: (_, s) =>
          AdminCourseScreen(courseId: s.pathParameters['courseId']!),
    ),
    GoRoute(
      path: AdminPaths.lessonCreatePattern,
      builder: (_, s) =>
          AdminLessonFormScreen(courseId: s.pathParameters['courseId']!),
    ),
    GoRoute(
      path: AdminPaths.lessonEditPattern,
      builder: (_, s) => AdminLessonFormScreen(
        courseId: s.pathParameters['courseId']!,
        lessonNo: int.parse(s.pathParameters['lessonNo']!),
      ),
    ),
  ]);
  addTearDown(router.dispose);
  await tester.pumpWidget(ProviderScope(
    overrides: <Override>[
      currentUserIdProvider.overrideWithValue('admin'),
      courseRepositoryProvider.overrideWithValue(courses ?? FakeCourses()),
      courseAdminRepositoryProvider.overrideWithValue(admin ?? FakeAdmin()),
    ],
    child: MaterialApp.router(
      theme: HvpTheme.light(),
      darkTheme: HvpTheme.dark(),
      themeMode: ThemeMode.dark,
      routerConfig: router,
    ),
  ));
  await tester.pumpAndSettle();
  if (push != null) {
    unawaited(router.push<void>(push));
    await tester.pumpAndSettle();
  }
}

/// Opens a form on top of a "HOME" page, so leaving it is a real pop.
Future<void> _pumpForm(WidgetTester tester, String path, {FakeAdmin? admin}) =>
    _pump(tester, initial: const Text('HOME'), admin: admin, push: path);

Finder _field(String label) =>
    find.byWidgetPredicate((w) => w is HvpTextField && w.label == label);

Finder _input(String label) =>
    find.descendant(of: _field(label), matching: find.byType(EditableText));

TextEditingController _controller(WidgetTester tester, String label) =>
    tester.widget<EditableText>(_input(label)).controller;

Future<void> _type(WidgetTester tester, String label, String text) async {
  await tester.enterText(_input(label), text);
  await tester.pump();
}

Future<void> _tapButton(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(HvpButton, label.toUpperCase()));
  await tester.pumpAndSettle();
}

void main() {
  group('CAT-05 courses tab', () {
    testWidgets('lists the courses with weeks and lesson count',
        (tester) async {
      await _pump(tester, initial: const AdminCoursesTab());
      expect(find.text('FOUNDATION'), findsOneWidget);
      expect(find.text('Nền tảng bộ pháp.'), findsOneWidget);
      expect(find.text('12 tuần · 3 bài'), findsOneWidget);
    });

    testWidgets('tapping a course opens its lessons', (tester) async {
      await _pump(tester, initial: const AdminCoursesTab());
      await tester.tap(find.text('FOUNDATION'));
      await tester.pumpAndSettle();
      expect(find.text('JAB (1)'), findsOneWidget);
    });

    testWidgets('shows an empty state without courses', (tester) async {
      await _pump(tester,
          initial: const AdminCoursesTab(),
          courses: FakeCourses(courses: <Course>[]));
      expect(find.text('CHƯA CÓ KHÓA HỌC'), findsOneWidget);
    });

    testWidgets('shows the error with a retry button', (tester) async {
      await _pump(tester,
          initial: const AdminCoursesTab(), courses: FakeCourses(fail: true));
      expect(find.text('Không tải được khóa học.'), findsOneWidget);
      expect(find.text('THỬ LẠI'), findsOneWidget);
    });
  });

  group('CAT-05 course lessons', () {
    testWidgets('groups lessons by week and flags assessment and advanced',
        (tester) async {
      await _pump(tester, initial: const AdminCourseScreen(courseId: 'c1'));
      expect(find.text('Tuần 1'), findsOneWidget);
      expect(find.text('Tuần 2'), findsOneWidget);
      expect(find.text('JAB (1)'), findsOneWidget);
      expect(find.text('Kiểm tra tuần'), findsOneWidget);
      expect(find.text('KIỂM TRA'), findsOneWidget);
      expect(find.text('NÂNG CAO'), findsOneWidget);
      expect(find.text('THÊM BÀI HỌC'), findsOneWidget);
    });

    testWidgets(
        'a course without lessons shows an empty state with an add button',
        (tester) async {
      await _pump(
        tester,
        initial: const AdminCourseScreen(courseId: 'c1'),
        courses: FakeCourses(lessons: <LessonSummary>[]),
      );
      expect(find.text('KHÓA HỌC CHƯA CÓ BÀI HỌC'), findsOneWidget);
      await _tapButton(tester, 'Thêm bài học');
      expect(find.text('THÊM BÀI HỌC'), findsWidgets);
      expect(_field('Tên bài học'), findsOneWidget);
    });

    testWidgets('shows the load error with a retry button', (tester) async {
      await _pump(tester,
          initial: const AdminCourseScreen(courseId: 'c1'),
          courses: FakeCourses(fail: true));
      expect(find.text('THỬ LẠI'), findsOneWidget);
    });

    testWidgets(
        'delete asks first: Hủy changes nothing, Xóa calls DELETE and refreshes',
        (tester) async {
      final admin = FakeAdmin();
      final courses = FakeCourses();
      await _pump(tester,
          initial: const AdminCourseScreen(courseId: 'c1'),
          courses: courses,
          admin: admin);

      Future<void> openDeleteDialog() async {
        await tester.tap(find.byTooltip('Thao tác với bài 3'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Xóa bài học'));
        await tester.pumpAndSettle();
      }

      await openDeleteDialog();
      expect(find.text('Xóa bài 3?'), findsOneWidget);
      expect(find.textContaining('số bài 3 vẫn được giữ chỗ'), findsOneWidget);
      await _tapButton(tester, 'Hủy');
      expect(admin.calls, isEmpty);
      expect(find.text('HOOK (1)'), findsOneWidget);

      await openDeleteDialog();
      courses.lessons.removeWhere((l) => l.lessonNo == 3);
      await _tapButton(tester, 'Xóa bài học');
      expect(admin.calls, <String>['delete c1/3']);
      expect(find.text('HOOK (1)'), findsNothing);
      expect(find.text('Đã xóa bài 3.'), findsOneWidget);
    });

    testWidgets(
        'a failed delete keeps the list and reports the backend message',
        (tester) async {
      final admin = FakeAdmin()
        ..error = const ApiException(
            code: 'NOT_FOUND',
            message: 'Không tìm thấy bài học.',
            statusCode: 404);
      await _pump(tester,
          initial: const AdminCourseScreen(courseId: 'c1'), admin: admin);
      await tester.tap(find.byTooltip('Thao tác với bài 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xóa bài học'));
      await tester.pumpAndSettle();
      await _tapButton(tester, 'Xóa bài học');
      expect(find.text('Không tìm thấy bài học.'), findsOneWidget);
      expect(find.text('JAB (1)'), findsOneWidget);
    });

    testWidgets('the menu and a tap open the edit form with the stored data',
        (tester) async {
      await _pump(tester, initial: const AdminCourseScreen(courseId: 'c1'));
      await tester.tap(find.text('JAB (1)'));
      await tester.pumpAndSettle();
      expect(find.text('SỬA BÀI HỌC'), findsOneWidget);
      expect(_controller(tester, 'Tên bài học').text, 'JAB (1)');
      expect(
          _controller(tester, 'Giáo án buổi tập').text, 'Khởi động\nĐấm bao');
      expect(_controller(tester, 'Mục tiêu').text, 'Mục tiêu cũ');
      expect(_controller(tester, 'Tuần').text, '1');
      expect(find.text('Số bài: 1 (không thể đổi)'), findsOneWidget);
    });
  });

  group('CAT-06 lesson form', () {
    const create = '/admin/training/courses/c1/lessons/create';
    const edit1 = '/admin/training/courses/c1/lessons/1/edit';

    testWidgets(
        'required title: an empty or blank title is refused on submit, inline',
        (tester) async {
      final admin = FakeAdmin();
      await _pumpForm(tester, create, admin: admin);
      expect(find.text('Nhập tên bài học.'),
          findsNothing); // not before the first submit
      await _type(tester, 'Tên bài học', '   ');
      expect(find.text('Nhập tên bài học.'),
          findsNothing); // nor while typing the first time
      await _tapButton(tester, 'Thêm bài học');
      expect(find.text('Nhập tên bài học.'), findsOneWidget);
      expect(admin.calls, isEmpty);
    });

    testWidgets('leaving a field shows its error right away', (tester) async {
      await _pumpForm(tester, create);
      await _type(tester, 'Tuần', '53');
      expect(find.text('Tuần từ 1 đến 52.'), findsNothing);
      await tester.tap(_input('Phụ đề'));
      await tester.pumpAndSettle();
      expect(find.text('Tuần từ 1 đến 52.'), findsOneWidget);
    });

    testWidgets(
        'the first invalid field gets the focus and typed data survives the error',
        (tester) async {
      await _pumpForm(tester, create);
      await _type(tester, 'Phụ đề', 'Giữ lại');
      await _tapButton(tester, 'Thêm bài học');
      expect(
          tester.widget<EditableText>(_input('Tên bài học')).focusNode.hasFocus,
          isTrue);
      expect(_controller(tester, 'Phụ đề').text, 'Giữ lại');
    });

    testWidgets(
        'text limits cut typing at 200 / 200 / 2000 / 4000 and numbers drop letters',
        (tester) async {
      await _pumpForm(tester, create);
      await _type(tester, 'Tên bài học', 'a' * 201);
      expect(_controller(tester, 'Tên bài học').text.length, 200);
      await _type(tester, 'Phụ đề', 'b' * 201);
      expect(_controller(tester, 'Phụ đề').text.length, 200);
      await _type(tester, 'Mục tiêu', 'c' * 2001);
      expect(_controller(tester, 'Mục tiêu').text.length, 2000);
      await _type(tester, 'Giáo án buổi tập', 'd' * 4001);
      expect(_controller(tester, 'Giáo án buổi tập').text.length, 4000);
      await _type(tester, 'Tuần', 'a-5.7');
      expect(_controller(tester, 'Tuần').text, '57');
    });

    testWidgets(
        'creates a lesson: trimmed text, drills one per line, no number sent, then returns',
        (tester) async {
      final admin = FakeAdmin();
      await _pumpForm(tester, create, admin: admin);
      await _type(tester, 'Tên bài học', '  Đấm móc – Hook (1)  ');
      await _type(tester, 'Phụ đề', '   ');
      await _type(tester, 'Tuần', '12');
      await _type(tester, 'Mục tiêu', '  Giữ guard  ');
      await _type(tester, 'Giáo án buổi tập', ' Khởi động \n\n Đấm bao \n');
      await tester.tap(find.byType(Switch).at(1)); // Bài kiểm tra
      await tester.pump();
      await _tapButton(tester, 'Thêm bài học');

      expect(admin.calls, <String>['create c1']);
      final input = admin.created!;
      expect(input.title, 'Đấm móc – Hook (1)');
      expect(input.subtitle, isNull);
      expect(input.weekNo, 12);
      expect(input.objectives, 'Giữ guard');
      expect(input.content, <String, dynamic>{
        'drills': <String>['Khởi động', 'Đấm bao'],
      });
      expect(input.isAssessment, isTrue);
      expect(input.isGraduation, isFalse);
      expect(input.isAdvanced, isFalse);
      expect(input.lessonNo, isNull);
      expect(find.text('Đã thêm bài 4.'), findsOneWidget);
      expect(find.text('HOME'), findsOneWidget);
    });

    testWidgets(
        'on a short screen, saving shows the error of a field scrolled away',
        (tester) async {
      final admin = FakeAdmin();
      await _pumpForm(tester, create, admin: admin);
      tester.view.physicalSize = const Size(390 * 3, 640 * 3);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(Switch).first);
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
          find.widgetWithText(HvpButton, 'THÊM BÀI HỌC'), 200,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await _tapButton(tester, 'Thêm bài học');
      expect(admin.calls, isEmpty);
      expect(find.text('Nhập tên bài học.').hitTestable(), findsOneWidget);
    });

    testWidgets('choosing the number by hand needs a valid number and sends it',
        (tester) async {
      final admin = FakeAdmin();
      await _pumpForm(tester, create, admin: admin);
      expect(_field('Số bài'), findsNothing);
      await tester.tap(find.byType(Switch).first);
      await tester.pump();
      await _type(tester, 'Tên bài học', 'Bài khôi phục');
      await _tapButton(tester, 'Thêm bài học');
      expect(find.text('Số bài từ 1 đến 999.'), findsOneWidget);
      expect(admin.calls, isEmpty);
      await _type(tester, 'Số bài',
          '1000'); // the box holds 3 digits, so a 4th never lands
      expect(_controller(tester, 'Số bài').text, '100');
      await _type(tester, 'Số bài', '0');
      await _tapButton(tester, 'Thêm bài học');
      expect(find.text('Số bài từ 1 đến 999.'), findsOneWidget);
      expect(admin.calls, isEmpty);
      await _type(tester, 'Số bài', '2');
      await _tapButton(tester, 'Thêm bài học');
      expect(admin.created!.lessonNo, 2);
      expect(find.text('Đã thêm bài 2.'), findsOneWidget);
    });

    testWidgets(
        'a number already in use is reported under the number field and nothing is lost',
        (tester) async {
      final admin = FakeAdmin()
        ..error = const ApiException(
            code: 'LESSON_EXISTS',
            message: 'Bài học số 1 đã tồn tại trong khóa này.',
            statusCode: 409);
      await _pumpForm(tester, create, admin: admin);
      await tester.tap(find.byType(Switch).first);
      await tester.pump();
      await _type(tester, 'Tên bài học', 'Trùng số');
      await _type(tester, 'Số bài', '1');
      await _tapButton(tester, 'Thêm bài học');
      expect(
          find.text('Bài học số 1 đã tồn tại trong khóa này.'), findsOneWidget);
      expect(_controller(tester, 'Tên bài học').text, 'Trùng số');
      expect(find.byType(AdminLessonFormScreen), findsOneWidget);
      // Editing the number clears the server error and lets the admin try again.
      admin.error = null;
      await _type(tester, 'Số bài', '9');
      expect(
          find.text('Bài học số 1 đã tồn tại trong khóa này.'), findsNothing);
      await _tapButton(tester, 'Thêm bài học');
      expect(admin.created!.lessonNo, 9);
    });

    testWidgets(
        'another backend error appears in a banner and the form stays filled',
        (tester) async {
      final admin = FakeAdmin()
        ..error = const ApiException(
            code: 'UNKNOWN', message: 'Máy chủ đang bận.', statusCode: 500);
      await _pumpForm(tester, create, admin: admin);
      await _type(tester, 'Tên bài học', 'Còn nguyên');
      await _tapButton(tester, 'Thêm bài học');
      expect(find.text('Máy chủ đang bận.'), findsOneWidget);
      expect(_controller(tester, 'Tên bài học').text, 'Còn nguyên');
      // The submit button is usable again after the failure.
      admin.error = null;
      await _tapButton(tester, 'Thêm bài học');
      expect(admin.calls.length, 2);
    });

    testWidgets(
        'submit is disabled while saving, so a second tap sends nothing',
        (tester) async {
      final admin = FakeAdmin()..gate = Completer<void>();
      await _pumpForm(tester, create, admin: admin);
      await _type(tester, 'Tên bài học', 'Một lần thôi');
      await tester.tap(find.widgetWithText(HvpButton, 'THÊM BÀI HỌC'));
      await tester.pump();
      expect(find.widgetWithText(HvpButton, 'ĐANG XỬ LÝ…'), findsOneWidget);
      await tester.tap(find.widgetWithText(HvpButton, 'ĐANG XỬ LÝ…'),
          warnIfMissed: false);
      await tester.pump();
      expect(admin.calls.length, 1);
      admin.gate!.complete();
      await tester.pumpAndSettle();
      expect(admin.calls.length, 1);
    });

    testWidgets(
        'edit sends only the changed field and keeps the other content keys',
        (tester) async {
      final admin = FakeAdmin();
      await _pumpForm(tester, edit1, admin: admin);
      await _type(tester, 'Tên bài học', '  JAB (1) – mới ');
      await _tapButton(tester, 'Lưu thay đổi');
      expect(admin.calls, <String>['update c1/1']);
      expect(
          admin.patched!.fields, <String, dynamic>{'title': 'JAB (1) – mới'});
      expect(find.text('Đã lưu bài 1.'), findsOneWidget);
    });

    testWidgets(
        'edit: changing the drills rewrites content but keeps its other keys',
        (tester) async {
      final admin = FakeAdmin();
      await _pumpForm(tester, edit1, admin: admin);
      await _type(tester, 'Giáo án buổi tập', 'Khởi động\nĐấm bao\nGiãn cơ');
      await _tapButton(tester, 'Lưu thay đổi');
      expect(admin.patched!.fields, <String, dynamic>{
        'content': <String, dynamic>{
          'drills': <String>['Khởi động', 'Đấm bao', 'Giãn cơ'],
          'equipmentNotes': 'Găng 12oz.',
        },
      });
    });

    testWidgets('edit: clearing the optional fields sends null for them',
        (tester) async {
      final admin = FakeAdmin();
      await _pumpForm(tester, edit1, admin: admin);
      await _type(tester, 'Phụ đề', '');
      await _type(tester, 'Tuần', '');
      await _type(tester, 'Mục tiêu', '   ');
      await _tapButton(tester, 'Lưu thay đổi');
      expect(admin.patched!.fields, <String, dynamic>{
        'subtitle': null,
        'weekNo': null,
        'objectives': null
      });
    });

    testWidgets('edit without changes sends nothing', (tester) async {
      final admin = FakeAdmin();
      await _pumpForm(tester, edit1, admin: admin);
      await _tapButton(tester, 'Lưu thay đổi');
      expect(admin.calls, isEmpty);
      expect(find.text('Chưa có thay đổi nào để lưu.'), findsOneWidget);
      expect(find.text('HOME'), findsOneWidget);
    });

    testWidgets('Hủy leaves without calling the backend', (tester) async {
      final admin = FakeAdmin();
      await _pumpForm(tester, create, admin: admin);
      await _type(tester, 'Tên bài học', 'Bỏ');
      await _tapButton(tester, 'Hủy');
      expect(admin.calls, isEmpty);
      expect(find.text('HOME'), findsOneWidget);
    });
  });
}
