import 'dart:convert';

import 'course.dart';

/// What an admin types into the lesson form (already trimmed; empty text is null).
class LessonInput {
  const LessonInput({
    required this.title,
    this.subtitle,
    this.weekNo,
    this.objectives,
    this.content,
    this.isAssessment = false,
    this.isGraduation = false,
    this.isAdvanced = false,
    this.lessonNo,
  });

  final String title;
  final String? subtitle;
  final int? weekNo;
  final String? objectives;

  /// Free-form JSON; null when the lesson has no extra content.
  final Map<String, dynamic>? content;
  final bool isAssessment;
  final bool isGraduation;
  final bool isAdvanced;

  /// Only used when creating: null lets the backend take the next free number.
  final int? lessonNo;

  /// Body of `POST /admin/courses/:courseId/lessons`.
  Map<String, dynamic> toCreateJson() => <String, dynamic>{
        if (lessonNo != null) 'lessonNo': lessonNo,
        'title': title,
        if (subtitle != null) 'subtitle': subtitle,
        if (weekNo != null) 'weekNo': weekNo,
        if (objectives != null) 'objectives': objectives,
        if (content != null) 'content': content,
        'isAssessment': isAssessment,
        'isGraduation': isGraduation,
        'isAdvanced': isAdvanced,
      };
}

/// Only the fields an admin changed: the body of `PATCH .../lessons/:lessonNo`
/// (a `null` value clears a nullable field). Empty means nothing to save.
class LessonPatch {
  const LessonPatch(this.fields);

  final Map<String, dynamic> fields;

  bool get isEmpty => fields.isEmpty;
}

bool _sameJson(Object? a, Object? b) => jsonEncode(a) == jsonEncode(b);

/// Fields of [after] that differ from the lesson as it was loaded ([before]).
LessonPatch lessonPatch(Lesson before, LessonInput after) {
  final b = before.summary;
  final beforeContent = before.content.isEmpty ? null : before.content;
  return LessonPatch(<String, dynamic>{
    if (after.title != b.title) 'title': after.title,
    if (after.subtitle != b.subtitle) 'subtitle': after.subtitle,
    if (after.weekNo != b.weekNo) 'weekNo': after.weekNo,
    if (after.objectives != before.objectives) 'objectives': after.objectives,
    if (!_sameJson(after.content, beforeContent)) 'content': after.content,
    if (after.isAssessment != b.isAssessment)
      'isAssessment': after.isAssessment,
    if (after.isGraduation != b.isGraduation)
      'isGraduation': after.isGraduation,
    if (after.isAdvanced != b.isAdvanced) 'isAdvanced': after.isAdvanced,
  });
}
