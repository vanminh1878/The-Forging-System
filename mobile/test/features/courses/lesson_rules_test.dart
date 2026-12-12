import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/features/courses/domain/course.dart';
import 'package:hvp_forging/features/courses/domain/lesson_input.dart';
import 'package:hvp_forging/features/courses/domain/lesson_rules.dart';

String _chars(int n) => List<String>.filled(n, 'a').join();

const _summary = LessonSummary(
  lessonNo: 3,
  weekNo: 2,
  title: 'COMBO 1-2',
  subtitle: 'Tuần 2',
  isAssessment: false,
  isGraduation: false,
  isAdvanced: false,
);

Lesson _lesson(
        {Map<String, dynamic> content = const <String, dynamic>{},
        String? objectives = 'Mục tiêu'}) =>
    Lesson(
        courseId: 'c1',
        summary: _summary,
        objectives: objectives,
        content: content);

LessonInput _same({
  String title = 'COMBO 1-2',
  Map<String, dynamic>? content,
  bool isAdvanced = false,
  String? objectives = 'Mục tiêu',
  int? weekNo = 2,
  String? subtitle = 'Tuần 2',
}) =>
    LessonInput(
      title: title,
      subtitle: subtitle,
      weekNo: weekNo,
      objectives: objectives,
      content: content,
      isAdvanced: isAdvanced,
    );

void main() {
  group('title (required, 1-200 after trim)', () {
    test('empty, spaces only and full-width spaces are rejected', () {
      expect(validateLessonTitle(null), 'Nhập tên bài học.');
      expect(validateLessonTitle(''), 'Nhập tên bài học.');
      expect(validateLessonTitle('   \t '), 'Nhập tên bài học.');
      expect(validateLessonTitle('　　'), 'Nhập tên bài học.');
    });

    test('boundaries 1, 199, 200 pass and 201 fails', () {
      expect(validateLessonTitle('a'), isNull);
      expect(validateLessonTitle(_chars(199)), isNull);
      expect(validateLessonTitle(_chars(200)), isNull);
      expect(validateLessonTitle(_chars(201)), 'Tên bài học tối đa 200 ký tự.');
    });

    test('padding does not count towards the limit', () {
      expect(validateLessonTitle('  ${_chars(200)}  '), isNull);
    });

    test(
        'Vietnamese (NFC and NFD), special characters and emoji are plain text',
        () {
      expect(validateLessonTitle('Đấm móc – Hook (1) / "tuần 2"'), isNull);
      expect(validateLessonTitle('Đấm móc'), isNull);
      expect(validateLessonTitle('Dạ̣'), isNull);
      expect(validateLessonTitle('Ｊａｂ　ｃｒｏｓｓ'), isNull);
      // JS counts UTF-16 units like Dart: 101 emoji are 202 units, which the backend refuses.
      expect(validateLessonTitle('🥊' * 100), isNull);
      expect(validateLessonTitle('🥊' * 101), isNotNull);
    });
  });

  group('optional texts', () {
    test('subtitle 200 passes, 201 fails; blank passes', () {
      expect(validateLessonSubtitle(null), isNull);
      expect(validateLessonSubtitle('   '), isNull);
      expect(validateLessonSubtitle(_chars(200)), isNull);
      expect(validateLessonSubtitle(_chars(201)), 'Phụ đề tối đa 200 ký tự.');
    });

    test('objectives 2000 passes, 2001 fails', () {
      expect(validateLessonObjectives(_chars(2000)), isNull);
      expect(validateLessonObjectives(_chars(2001)),
          'Mục tiêu tối đa 2000 ký tự.');
    });

    test('drills 4000 passes, 4001 fails', () {
      expect(validateLessonDrills(_chars(4000)), isNull);
      expect(validateLessonDrills(_chars(4001)),
          'Giáo án buổi tập tối đa 4000 ký tự.');
    });

    test('nullIfBlank trims and turns empty into null', () {
      expect(nullIfBlank('  x  '), 'x');
      expect(nullIfBlank('   '), isNull);
      expect(nullIfBlank(null), isNull);
    });
  });

  group('week (optional, 1-52)', () {
    test('blank means no week', () {
      expect(validateLessonWeek(null), isNull);
      expect(validateLessonWeek('  '), isNull);
    });

    test('boundaries 0, 1, 52, 53', () {
      expect(validateLessonWeek('0'), 'Tuần từ 1 đến 52.');
      expect(validateLessonWeek('1'), isNull);
      expect(validateLessonWeek('52'), isNull);
      expect(validateLessonWeek('53'), 'Tuần từ 1 đến 52.');
    });

    test('negative, decimal, text and huge numbers fail', () {
      for (final bad in <String>[
        '-1',
        '1.5',
        '1,5',
        'abc',
        '99999999999999999999'
      ]) {
        expect(validateLessonWeek(bad), 'Tuần từ 1 đến 52.', reason: bad);
      }
    });
  });

  group('lesson number (required while chosen by hand, 1-999)', () {
    test('boundaries 0, 1, 999, 1000', () {
      expect(validateLessonNo('0'), 'Số bài từ 1 đến 999.');
      expect(validateLessonNo('1'), isNull);
      expect(validateLessonNo('999'), isNull);
      expect(validateLessonNo('1000'), 'Số bài từ 1 đến 999.');
    });

    test('empty, negative, decimal and text fail', () {
      for (final bad in <String?>[null, '', '  ', '-3', '2.5', 'x']) {
        expect(validateLessonNo(bad), 'Số bài từ 1 đến 999.', reason: '$bad');
      }
    });
  });

  group('drills text', () {
    test('parseDrills trims lines, drops empty ones and accepts CRLF', () {
      expect(parseDrills('  Khởi động \r\n\r\n  Đấm bao  \n   \n'),
          <String>['Khởi động', 'Đấm bao']);
      expect(parseDrills('   '), isEmpty);
    });

    test('drillsOf reads a list, a lone string, and ignores anything else', () {
      expect(
          drillsOf(<String, dynamic>{
            'drills': <dynamic>['a', 3, 'b']
          }),
          <String>['a', 'b']);
      expect(drillsOf(<String, dynamic>{'drills': 'a\nb'}), <String>['a', 'b']);
      expect(drillsOf(<String, dynamic>{'drills': 7}), isEmpty);
      expect(drillsOf(const <String, dynamic>{}), isEmpty);
    });

    test('contentWithDrills replaces drills and keeps every other key', () {
      final existing = <String, dynamic>{
        'drills': <String>['old'],
        'equipmentNotes': 'Găng 12oz.',
        'coachMeta': <String, dynamic>{'x': 1},
      };
      expect(contentWithDrills(existing, <String>['a', 'b']), <String, dynamic>{
        'drills': <String>['a', 'b'],
        'equipmentNotes': 'Găng 12oz.',
        'coachMeta': <String, dynamic>{'x': 1},
      });
      // The stored map is never mutated.
      expect(existing['drills'], <String>['old']);
    });

    test('no drills removes the key; nothing left means null content', () {
      expect(
          contentWithDrills(<String, dynamic>{
            'drills': <String>['a'],
            'k': 1
          }, const <String>[]),
          <String, dynamic>{'k': 1});
      expect(
          contentWithDrills(<String, dynamic>{
            'drills': <String>['a']
          }, const <String>[]),
          isNull);
      expect(contentWithDrills(const <String, dynamic>{}, const <String>[]),
          isNull);
    });
  });

  group('LessonInput.toCreateJson', () {
    test('sends only what is set and always the three flags', () {
      expect(const LessonInput(title: 'JAB').toCreateJson(), <String, dynamic>{
        'title': 'JAB',
        'isAssessment': false,
        'isGraduation': false,
        'isAdvanced': false,
      });
    });

    test('carries every filled field and the chosen number', () {
      const input = LessonInput(
        title: 'JAB',
        subtitle: 'sub',
        weekNo: 4,
        objectives: 'obj',
        content: <String, dynamic>{
          'drills': <String>['a']
        },
        isAssessment: true,
        isGraduation: true,
        isAdvanced: true,
        lessonNo: 12,
      );
      expect(input.toCreateJson(), <String, dynamic>{
        'lessonNo': 12,
        'title': 'JAB',
        'subtitle': 'sub',
        'weekNo': 4,
        'objectives': 'obj',
        'content': <String, dynamic>{
          'drills': <String>['a']
        },
        'isAssessment': true,
        'isGraduation': true,
        'isAdvanced': true,
      });
    });
  });

  group('lessonPatch', () {
    test('nothing changed means an empty patch', () {
      expect(lessonPatch(_lesson(), _same()).isEmpty, isTrue);
    });

    test('an empty stored content equals no content', () {
      expect(lessonPatch(_lesson(), _same(content: null)).isEmpty, isTrue);
    });

    test('only changed fields are sent', () {
      final patch =
          lessonPatch(_lesson(), _same(title: 'Mới', isAdvanced: true));
      expect(
          patch.fields, <String, dynamic>{'title': 'Mới', 'isAdvanced': true});
    });

    test('a cleared optional field is sent as null', () {
      final patch = lessonPatch(
          _lesson(), _same(subtitle: null, weekNo: null, objectives: null));
      expect(patch.fields, <String, dynamic>{
        'subtitle': null,
        'weekNo': null,
        'objectives': null
      });
    });

    test('changed content is sent whole, other keys included', () {
      final stored = _lesson(content: <String, dynamic>{
        'drills': <String>['a'],
        'k': 'v',
      });
      final next = <String, dynamic>{
        'drills': <String>['a', 'b'],
        'k': 'v',
      };
      expect(lessonPatch(stored, _same(content: next)).fields,
          <String, dynamic>{'content': next});
    });

    test('clearing the last content sends null', () {
      final stored = _lesson(content: <String, dynamic>{
        'drills': <String>['a']
      });
      expect(lessonPatch(stored, _same(content: null)).fields,
          <String, dynamic>{'content': null});
    });
  });
}
