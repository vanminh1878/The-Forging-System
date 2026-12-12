/// Academy / exam results and the coach's attitude allowance (ATD-03..08). Pure Dart.
library;

import '../../schedule/domain/schedule_models.dart'
    show SessionStatus, SessionType;
import 'coach_session.dart';
import 'roster_member.dart';

/// The PASS / FAIL result of an Academy or exam session (`academyResult`).
enum AcademyResult {
  pass('PASS', 'Đạt'),
  fail('FAIL', 'Không đạt');

  const AcademyResult(this.wire, this.label);

  final String wire;
  final String label;

  /// Null when the coach has not recorded a result yet.
  static AcademyResult? parse(String? value) {
    for (final r in AcademyResult.values) {
      if (r.wire == value) return r;
    }
    return null;
  }
}

/// Academy and exam sessions earn their points from a recorded result.
bool takesAcademyResult(CoachSession session) =>
    session.isExam || session.sessionType == SessionType.academy;

/// Only a learner confirmed as passed can get a result; a recorded pass is final.
bool canRecordAcademy(RosterMember member) =>
    member.status == SessionStatus.confirmedPass &&
    member.academyResult != AcademyResult.pass;

/// Why a learner cannot get a result, or null when they can.
String? academyBlockReason(RosterMember member) {
  if (member.academyResult == AcademyResult.pass) {
    return 'Đã Đạt kiểm tra nên không đổi được. Liên hệ quản trị viên nếu cần điều chỉnh điểm.';
  }
  if (member.status != SessionStatus.confirmedPass) {
    return 'Chỉ ghi được kết quả cho học viên đã được xác nhận Đạt ở buổi này.';
  }
  return null;
}

/// A result for one learner. [note] null keeps the stored note, an empty text clears it.
class AcademyInput {
  const AcademyInput({required this.passed, this.note});

  final bool passed;
  final String? note;
}

/// A result for one learner of a batch (ATD-08).
class AcademyEntry {
  const AcademyEntry({required this.memberId, required this.passed, this.note});

  final String memberId;
  final bool passed;
  final String? note;
}

/// What was recorded for one learner.
class AcademyOutcome {
  const AcademyOutcome({
    required this.memberId,
    required this.result,
    this.note,
    this.dpAwarded = 0,
    this.marksAwarded = 0,
    this.academyDp = 0,
    this.academyMarks = 0,
    this.warnings = const <String>[],
  });

  final String memberId;
  final AcademyResult result;
  final String? note;

  /// Totals of the whole session.
  final int dpAwarded;
  final int marksAwarded;

  /// Posted by this call only (0 for a repeat or a fail).
  final int academyDp;
  final int academyMarks;

  /// Saved, but something expected did not happen (Vietnamese sentences).
  final List<String> warnings;
}

/// One line of a batch: recorded, or skipped with the reason.
class AcademyBulkItem {
  const AcademyBulkItem({required this.memberId, this.outcome, this.error});

  final String memberId;
  final AcademyOutcome? outcome;
  final String? error;

  bool get isSkipped => outcome == null;
}

class AcademyBulkOutcome {
  const AcademyBulkOutcome(this.items);

  final List<AcademyBulkItem> items;

  int get recorded => items.where((i) => !i.isSkipped).length;
  int get skipped => items.length - recorded;
  int get passed =>
      items.where((i) => i.outcome?.result == AcademyResult.pass).length;
  int get failed =>
      items.where((i) => i.outcome?.result == AcademyResult.fail).length;

  /// Whether there is something the coach has to read.
  bool get needsAttention =>
      skipped > 0 || items.any((i) => i.outcome?.warnings.isNotEmpty ?? false);
}

/// One counter of the allowance: grants allowed, used and left.
class QuotaPart {
  const QuotaPart(
      {required this.limit, required this.used, required this.remaining});

  final int limit;
  final int used;
  final int remaining;
}

/// What is left of the coach's attitude grants today and this month (ATD-04).
class AttitudeQuota {
  const AttitudeQuota(
      {required this.date, required this.day, required this.month});

  /// Local calendar day (`YYYY-MM-DD`) the daily count refers to.
  final String date;
  final QuotaPart day;
  final QuotaPart month;

  bool get canGrant => day.remaining > 0 && month.remaining > 0;

  /// One line for the form: what is left today and this month.
  String get summary =>
      'Còn ${day.remaining}/${day.limit} lượt hôm nay · ${month.remaining}/${month.limit} lượt tháng này';

  /// Why no grant is possible, or null when there is still one.
  String? get exhaustedMessage {
    if (day.remaining <= 0) {
      return 'Bạn đã hết lượt thưởng điểm thái độ hôm nay: đánh giá vẫn được lưu nhưng không thưởng được.';
    }
    if (month.remaining <= 0) {
      return 'Bạn đã hết lượt thưởng điểm thái độ trong tháng: đánh giá vẫn được lưu nhưng không thưởng được.';
    }
    return null;
  }
}

/// The note limit is the one of the attendance API.
const int academyNoteLimit = 500;
