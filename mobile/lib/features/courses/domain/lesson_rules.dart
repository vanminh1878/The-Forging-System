/// Limits of the lesson form; they mirror the backend validation in `course.routes.ts`.
abstract final class LessonLimits {
  static const int titleMax = 200;
  static const int subtitleMax = 200;
  static const int objectivesMax = 2000;

  /// The backend accepts any JSON; the form caps the drills text so one lesson stays readable.
  static const int drillsMax = 4000;
  static const int weekMin = 1;
  static const int weekMax = 52;
  static const int lessonNoMin = 1;
  static const int lessonNoMax = 999;
}

/// The `content` key the form edits; any other key an admin set elsewhere is kept as is.
const String drillsKey = 'drills';

String? validateLessonTitle(String? value) {
  final text = (value ?? '').trim();
  if (text.isEmpty) return 'Nhập tên bài học.';
  if (text.length > LessonLimits.titleMax) {
    return 'Tên bài học tối đa ${LessonLimits.titleMax} ký tự.';
  }
  return null;
}

String? validateLessonSubtitle(String? value) =>
    _maxLength(value, LessonLimits.subtitleMax, 'Phụ đề');

String? validateLessonObjectives(String? value) =>
    _maxLength(value, LessonLimits.objectivesMax, 'Mục tiêu');

String? validateLessonDrills(String? value) =>
    _maxLength(value, LessonLimits.drillsMax, 'Giáo án buổi tập');

/// Blank is allowed (the lesson is not placed in a week yet).
String? validateLessonWeek(String? value) {
  final text = (value ?? '').trim();
  if (text.isEmpty) return null;
  final week = int.tryParse(text);
  if (week == null ||
      week < LessonLimits.weekMin ||
      week > LessonLimits.weekMax) {
    return 'Tuần từ ${LessonLimits.weekMin} đến ${LessonLimits.weekMax}.';
  }
  return null;
}

/// Required: only checked while the admin picks the number by hand.
String? validateLessonNo(String? value) {
  final number = int.tryParse((value ?? '').trim());
  if (number == null ||
      number < LessonLimits.lessonNoMin ||
      number > LessonLimits.lessonNoMax) {
    return 'Số bài từ ${LessonLimits.lessonNoMin} đến ${LessonLimits.lessonNoMax}.';
  }
  return null;
}

String? _maxLength(String? value, int max, String label) =>
    (value ?? '').trim().length > max ? '$label tối đa $max ký tự.' : null;

/// Trimmed text, or null when nothing is left.
String? nullIfBlank(String? value) {
  final text = (value ?? '').trim();
  return text.isEmpty ? null : text;
}

/// One drill per line: trims every line and drops the empty ones.
List<String> parseDrills(String text) => text
    .split(RegExp(r'\r?\n'))
    .map((line) => line.trim())
    .where((line) => line.isNotEmpty)
    .toList(growable: false);

/// Drills of a stored `content`, as one line each (a lone string counts as one block of lines).
List<String> drillsOf(Map<String, dynamic> content) {
  final value = content[drillsKey];
  if (value is List) return value.whereType<String>().toList(growable: false);
  if (value is String) return parseDrills(value);
  return const <String>[];
}

/// `content` with its drills replaced; the other keys are carried over untouched.
/// No drills removes the key, and an empty result is null (no content).
Map<String, dynamic>? contentWithDrills(
    Map<String, dynamic> existing, List<String> drills) {
  final next = Map<String, dynamic>.of(existing);
  if (drills.isEmpty) {
    next.remove(drillsKey);
  } else {
    next[drillsKey] = drills;
  }
  return next.isEmpty ? null : next;
}
