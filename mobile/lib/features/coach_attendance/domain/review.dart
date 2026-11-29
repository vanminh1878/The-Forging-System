/// What the coach records and what the backend answers. Pure Dart.
library;

import '../../schedule/domain/schedule_models.dart' show SessionStatus;
import 'coach_session.dart';

/// Limits of the attendance API (docs/api/attendance.md).
abstract final class ReviewLimits {
  static const int note = 500;
  static const int attitudeReason = 200;
  static const int percentDigits = 3;
}

/// Quick picks for the attitude reason; the coach may type another one.
const List<String> attitudeReasons = <String>[
  'Đúng giờ',
  'Chủ động',
  'Hỗ trợ bạn tập',
  'Kỷ luật tốt',
  'Tiến bộ rõ rệt',
];

const String percentError = 'Vui lòng nhập % hoàn thành từ 0 đến 100.';
const String reasonError = 'Vui lòng nhập lý do (tối đa 200 ký tự).';

/// The whole number typed in the completion field, or null when invalid.
int? parsePercent(String? text) {
  final value = int.tryParse((text ?? '').trim());
  return value == null || value < 0 || value > 100 ? null : value;
}

/// One verdict, for one learner or for a selection.
class ReviewInput {
  const ReviewInput.absent({this.note})
      : present = false,
        completionPercent = null,
        attitudeReason = null;

  const ReviewInput.present({
    required int this.completionPercent,
    this.attitudeReason,
    this.note,
  }) : present = true;

  final bool present;
  final int? completionPercent;

  /// Non-null grants the attitude points.
  final String? attitudeReason;

  /// Null keeps the stored note.
  final String? note;
}

/// What was recorded for one learner.
class ReviewOutcome {
  const ReviewOutcome({
    required this.memberId,
    required this.status,
    this.dpAwarded = 0,
    this.marksAwarded = 0,
    this.attitudeGranted = false,
    this.sessionRefunded = false,
    this.warnings = const <String>[],
  });

  final String memberId;
  final SessionStatus status;
  final int dpAwarded;
  final int marksAwarded;
  final bool attitudeGranted;

  /// The package session taken at check-in was given back.
  final bool sessionRefunded;

  /// Saved, but something expected did not happen (Vietnamese sentences).
  final List<String> warnings;
}

/// One line of a bulk review: recorded, or skipped with the reason.
class BulkItem {
  const BulkItem({required this.memberId, this.outcome, this.error});

  final String memberId;
  final ReviewOutcome? outcome;
  final String? error;

  bool get isSkipped => outcome == null;
}

class BulkOutcome {
  const BulkOutcome(this.items);

  final List<BulkItem> items;

  int get reviewed => items.where((i) => !i.isSkipped).length;
  int get skipped => items.length - reviewed;

  /// Whether there is something the coach has to read.
  bool get needsAttention =>
      skipped > 0 || items.any((i) => i.outcome?.warnings.isNotEmpty ?? false);
}

/// Why a session cannot be reviewed yet (or at all).
enum ReviewBlock { cancelled, notStarted }

/// Null when the session is open for review, or unknown (the server decides).
ReviewBlock? reviewBlockOf(CoachSession? session, DateTime now) {
  if (session == null) return null;
  if (session.isCancelled) return ReviewBlock.cancelled;
  if (now.isBefore(session.startsAt)) return ReviewBlock.notStarted;
  return null;
}
