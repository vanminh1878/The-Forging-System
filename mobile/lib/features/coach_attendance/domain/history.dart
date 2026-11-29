/// The reviews I recorded (`GET /coach/attendance-history`). Pure Dart.
library;

import '../../schedule/domain/schedule_models.dart' show SessionStatus;

enum HistoryStatus {
  all(null, 'Tất cả'),
  passed(SessionStatus.confirmedPass, 'Đạt'),
  failed(SessionStatus.confirmedFail, 'Chưa đạt'),
  absent(SessionStatus.absent, 'Vắng mặt');

  const HistoryStatus(this.status, this.label);

  /// Null means no status filter.
  final SessionStatus? status;
  final String label;
}

/// A page of the history under a filter. [from] and [to] are local days of the
/// confirmation, both included.
class HistoryQuery {
  const HistoryQuery(
      {this.status = HistoryStatus.all, this.from, this.to, this.page = 1});

  final HistoryStatus status;
  final DateTime? from;
  final DateTime? to;
  final int page;

  bool get hasFilter =>
      status != HistoryStatus.all || from != null || to != null;

  @override
  bool operator ==(Object other) =>
      other is HistoryQuery &&
      other.status == status &&
      other.from == from &&
      other.to == to &&
      other.page == page;

  @override
  int get hashCode => Object.hash(status, from, to, page);
}

class HistoryEntry {
  const HistoryEntry({
    required this.attendanceId,
    required this.sessionId,
    required this.startsAt,
    required this.memberName,
    required this.status,
    required this.confirmedAt,
    this.sessionTitle,
    this.avatarUrl,
    this.completionPercent,
    this.dpAwarded = 0,
    this.marksAwarded = 0,
    this.attitudeReason,
    this.coachNote,
  });

  final String attendanceId;
  final String sessionId;
  final String? sessionTitle;
  final DateTime startsAt;
  final String memberName;
  final String? avatarUrl;
  final SessionStatus status;
  final int? completionPercent;
  final int dpAwarded;
  final int marksAwarded;

  /// Non-null when attitude points were granted.
  final String? attitudeReason;
  final String? coachNote;
  final DateTime confirmedAt;
}

/// One page, with the totals of everything the filter matches.
class HistoryPage {
  const HistoryPage({
    required this.items,
    this.page = 1,
    this.totalPages = 1,
    this.total = 0,
    this.passed = 0,
    this.dp = 0,
    this.attitude = 0,
  });

  final List<HistoryEntry> items;
  final int page;
  final int totalPages;
  final int total;
  final int passed;
  final int dp;
  final int attitude;
}
