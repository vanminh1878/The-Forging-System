/// The coach's own sessions (`GET /coach/sessions`). Pure Dart.
library;

import '../../schedule/domain/schedule_models.dart' show SessionType;

class CoachSession {
  const CoachSession({
    required this.sessionId,
    required this.sessionType,
    required this.isExam,
    required this.isCancelled,
    required this.startsAt,
    required this.endsAt,
    required this.date,
    required this.branchName,
    required this.registered,
    required this.checkedIn,
    required this.reviewed,
    this.className,
    this.title,
    this.lessonPlanTitle,
  });

  final String sessionId;
  final String? className;
  final String? title;
  final SessionType sessionType;
  final bool isExam;
  final bool isCancelled;
  final DateTime startsAt;
  final DateTime endsAt;

  /// Local calendar day (`YYYY-MM-DD`), as sent by the API.
  final String date;
  final String branchName;
  final String? lessonPlanTitle;

  /// Learners on the roster, how many checked in, how many were reviewed.
  final int registered;
  final int checkedIn;
  final int reviewed;

  String get displayTitle => title ?? className ?? sessionType.label;

  /// Learners still waiting for a review.
  int get pending => registered > reviewed ? registered - reviewed : 0;

  /// 0..1 share of the roster already reviewed.
  double get progress =>
      registered == 0 ? 0 : (reviewed / registered).clamp(0, 1).toDouble();

  bool get isDone => registered > 0 && pending == 0;
}

/// Totals of one day; cancelled sessions are not work to do.
class CoachDaySummary {
  const CoachDaySummary(
      {required this.sessions, required this.learners, required this.reviewed});

  factory CoachDaySummary.of(Iterable<CoachSession> items) {
    var sessions = 0;
    var learners = 0;
    var reviewed = 0;
    for (final s in items.where((s) => !s.isCancelled)) {
      sessions++;
      learners += s.registered;
      reviewed += s.registered - s.pending;
    }
    return CoachDaySummary(
        sessions: sessions, learners: learners, reviewed: reviewed);
  }

  final int sessions;
  final int learners;
  final int reviewed;

  int get pending => learners - reviewed;
  double get progress => learners == 0 ? 0 : reviewed / learners;
}
