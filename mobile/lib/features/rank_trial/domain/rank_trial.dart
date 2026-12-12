/// Rank Trial requests as examiners see them (`GET /rank-trials`, RT-05..08).
library;

import '../../../core/utils/formatters.dart';

/// Longest note the decision endpoint accepts (UTF-16 code units, like the API).
const int rankTrialNoteMaxLength = 500;

/// Learners per page of the queue.
const int rankTrialPageSize = 20;

enum RankTrialStatus {
  pending('PENDING', 'Chờ chấm'),
  scheduled('SCHEDULED', 'Đã xếp lịch'),
  passed('PASSED', 'Đạt'),
  failed('FAILED', 'Không đạt'),
  cancelled('CANCELLED', 'Đã huỷ'),
  unknown('', 'Không xác định');

  const RankTrialStatus(this.wire, this.label);

  final String wire;
  final String label;

  /// Still waiting for a decision.
  bool get isOpen => this == pending || this == scheduled;

  static RankTrialStatus parse(String? value) => values.firstWhere(
        (status) => status.wire == value,
        orElse: () => unknown,
      );
}

/// Who finalises the trial, set by the target rank.
enum RankTrialApprover {
  coach('COACH', 'Coach'),
  headCoach('HEAD_COACH', 'Head Coach'),
  admin('ADMIN', 'Quản trị viên');

  const RankTrialApprover(this.wire, this.label);

  final String wire;
  final String label;

  /// An unrecognised role is treated as Admin-only, the narrowest permission.
  static RankTrialApprover parse(String? value) => values.firstWhere(
        (approver) => approver.wire == value,
        orElse: () => admin,
      );
}

enum RankTrialDecision {
  pass('PASS'),
  fail('FAIL');

  const RankTrialDecision(this.wire);

  final String wire;
}

/// Which app shell is looking at the queue.
enum RankTrialAudience {
  coach,
  admin;

  /// Mirrors the backend rule so the screen does not offer a sure 403; the
  /// backend stays the source of truth.
  bool canDecide(RankTrial trial) =>
      trial.status.isOpen &&
      (this == admin || trial.approverRole != RankTrialApprover.admin);
}

class RankTrial {
  const RankTrial({
    required this.id,
    required this.memberName,
    required this.targetRankName,
    required this.targetRankOrder,
    required this.status,
    required this.approverRole,
    required this.requestedAt,
    this.currentRankName,
    this.dp,
    this.monthsInRank,
    this.evaluatedAt,
    this.resultNote,
  });

  final String id;
  final String memberName;
  final String targetRankName;
  final int targetRankOrder;
  final RankTrialStatus status;
  final RankTrialApprover approverRole;
  final DateTime? requestedAt;

  /// Standing captured when the learner sent the request.
  final String? currentRankName;
  final int? dp;
  final double? monthsInRank;

  final DateTime? evaluatedAt;
  final String? resultNote;

  /// A trial is always for the rank right above the learner's own.
  int get currentRankOrder => targetRankOrder - 1;
}

/// What one rank asks for (`GET /ranks`).
class RankTrialRank {
  const RankTrialRank({
    required this.order,
    required this.name,
    required this.dpThreshold,
    required this.minActiveMonths,
  });

  final int order;
  final String name;
  final int dpThreshold;

  /// Months to spend in the rank below; 0 when there is no waiting period.
  final int minActiveMonths;
}

/// Whole days a request has waited, counted on the Vietnamese calendar.
int rankTrialWaitingDays(DateTime requestedAt, DateTime now) {
  DateTime day(DateTime instant) {
    final local = toVietnamTime(instant);
    return DateTime.utc(local.year, local.month, local.day);
  }

  final days = day(now).difference(day(requestedAt)).inDays;
  return days < 0 ? 0 : days;
}

/// One page of the queue.
class RankTrialPage {
  const RankTrialPage({
    required this.items,
    required this.page,
    required this.totalPages,
    required this.total,
  });

  final List<RankTrial> items;
  final int page;
  final int totalPages;
  final int total;
}

/// Trims the examiner's note; blank means "no note".
String? normalizeRankTrialNote(String? value) {
  final trimmed = value?.trim() ?? '';
  return trimmed.isEmpty ? null : trimmed;
}

/// Error message for the note field, or null when it can be sent.
String? validateRankTrialNote(String? value) {
  final length = normalizeRankTrialNote(value)?.length ?? 0;
  return length > rankTrialNoteMaxLength
      ? 'Ghi chú tối đa $rankTrialNoteMaxLength ký tự.'
      : null;
}
