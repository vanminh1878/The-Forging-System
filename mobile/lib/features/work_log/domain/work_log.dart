/// The learner's training history (`GET /me/work-log`). Pure Dart.
library;

import '../../schedule/domain/schedule_models.dart'
    show SessionStatus, SessionType;

enum WorkLogStatus {
  all(null, 'Tất cả'),
  awaiting(SessionStatus.awaitingCoach, 'Chờ xác nhận'),
  passed(SessionStatus.confirmedPass, 'Đạt'),
  failed(SessionStatus.confirmedFail, 'Chưa đạt'),
  absent(SessionStatus.absent, 'Vắng mặt');

  const WorkLogStatus(this.status, this.label);

  /// Null means no status filter.
  final SessionStatus? status;
  final String label;
}

/// A page under a filter. [from] and [to] are local days of the session, both
/// included.
class WorkLogQuery {
  const WorkLogQuery(
      {this.status = WorkLogStatus.all, this.from, this.to, this.page = 1});

  final WorkLogStatus status;
  final DateTime? from;
  final DateTime? to;
  final int page;

  bool get hasFilter =>
      status != WorkLogStatus.all || from != null || to != null;

  @override
  bool operator ==(Object other) =>
      other is WorkLogQuery &&
      other.status == status &&
      other.from == from &&
      other.to == to &&
      other.page == page;

  @override
  int get hashCode => Object.hash(status, from, to, page);
}

class WorkLogEntry {
  const WorkLogEntry({
    required this.attendanceId,
    required this.sessionId,
    required this.sessionType,
    required this.date,
    required this.startsAt,
    required this.endsAt,
    required this.branchName,
    required this.status,
    this.title,
    this.isExam = false,
    this.coachName,
    this.lessonPlanTitle,
    this.checkinAt,
    this.completionPercent,
    this.dpAwarded = 0,
    this.marksAwarded = 0,
    this.attitudeReason,
    this.coachNote,
  });

  final String attendanceId;
  final String sessionId;
  final String? title;
  final SessionType sessionType;
  final bool isExam;

  /// Local calendar day (`YYYY-MM-DD`) of the session.
  final String date;
  final DateTime startsAt;
  final DateTime endsAt;
  final String branchName;
  final String? coachName;
  final String? lessonPlanTitle;
  final SessionStatus status;
  final DateTime? checkinAt;
  final int? completionPercent;
  final int dpAwarded;
  final int marksAwarded;

  /// Non-null when the coach granted attitude points.
  final String? attitudeReason;
  final String? coachNote;

  String get displayTitle => title ?? sessionType.label;
}

/// The completion status in one sentence.
String resultSummary(WorkLogEntry entry) => switch (entry.status) {
      SessionStatus.confirmedPass => entry.dpAwarded > 0
          ? 'Bạn đã hoàn thành buổi tập.'
          : 'Bạn đã hoàn thành buổi tập. Buổi này không phát sinh điểm.',
      SessionStatus.confirmedFail =>
        'Chưa đạt ngưỡng hoàn thành nên buổi này không được cộng điểm.',
      SessionStatus.absent => 'Bạn được ghi nhận vắng mặt ở buổi này.',
      _ => 'Đang chờ Coach xác nhận. Điểm được cộng sau khi Coach xác nhận.',
    };

/// One page, with the totals of everything the filter matches.
class WorkLogPage {
  const WorkLogPage({
    required this.items,
    this.page = 1,
    this.totalPages = 1,
    this.total = 0,
    this.passed = 0,
    this.dp = 0,
    this.marks = 0,
  });

  final List<WorkLogEntry> items;
  final int page;
  final int totalPages;
  final int total;
  final int passed;
  final int dp;
  final int marks;
}

/// What the work log needs from the backend.
abstract class WorkLogRepository {
  /// `GET /me/work-log`: checked-in and reviewed sessions, newest first.
  Future<WorkLogPage> fetch(WorkLogQuery query);
}
