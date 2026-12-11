import 'package:hvp_forging/features/coach_attendance/domain/academy.dart';
import 'package:hvp_forging/features/coach_attendance/domain/coach_attendance_repository.dart';
import 'package:hvp_forging/features/coach_attendance/domain/coach_session.dart';
import 'package:hvp_forging/features/coach_attendance/domain/history.dart';
import 'package:hvp_forging/features/coach_attendance/domain/review.dart';
import 'package:hvp_forging/features/coach_attendance/domain/roster_member.dart';
import 'package:hvp_forging/features/schedule/domain/schedule_models.dart';

/// Wednesday 04/03/2026.
final DateTime coachToday = DateTime.utc(2026, 3, 4);

CoachSession sampleSession(
  String id, {
  String title = 'Boxing tối',
  String date = '2026-03-04',
  int registered = 12,
  int checkedIn = 9,
  int reviewed = 3,
  bool cancelled = false,
  bool exam = false,
  String? lesson = 'Jab và Cross',
}) =>
    CoachSession(
      sessionId: id,
      title: title,
      sessionType: SessionType.group,
      isExam: exam,
      isCancelled: cancelled,
      // 18:30-19:30 in Vietnam.
      startsAt: DateTime.parse('${date}T11:30:00Z'),
      endsAt: DateTime.parse('${date}T12:30:00Z'),
      date: date,
      branchName: 'The Corner',
      lessonPlanTitle: lesson,
      registered: registered,
      checkedIn: checkedIn,
      reviewed: reviewed,
    );

RosterMember sampleMember(
  String id, {
  String? name,
  SessionStatus status = SessionStatus.awaitingCoach,
  bool checkedIn = true,
  int? percent,
  int dp = 0,
  String? note,
  bool otherBranch = false,
  AcademyResult? academy,
}) =>
    RosterMember(
      memberId: id,
      memberCode: 'HVP-$id',
      fullName: name ?? 'Học viên $id',
      rankName: 'THE UNKNOWN',
      otherBranch: otherBranch,
      status: status,
      // 18:02 in Vietnam.
      checkinAt: checkedIn ? DateTime.parse('2026-03-04T11:02:00Z') : null,
      completionPercent: percent,
      dpAwarded: dp,
      coachNote: note,
      academyResult: academy,
    );

class FakeCoachAttendanceRepository implements CoachAttendanceRepository {
  Future<BulkOutcome> Function(List<String> ids, ReviewInput input)?
      onReviewMany;
  final List<(String, List<String>, ReviewInput)> bulkCalls =
      <(String, List<String>, ReviewInput)>[];

  @override
  Future<BulkOutcome> reviewMany(
      String sessionId, List<String> memberIds, ReviewInput input) async {
    bulkCalls.add((sessionId, memberIds, input));
    if (onReviewMany != null) return onReviewMany!(memberIds, input);
    return BulkOutcome(<BulkItem>[
      for (final id in memberIds)
        BulkItem(
          memberId: id,
          outcome:
              ReviewOutcome(memberId: id, status: SessionStatus.confirmedPass),
        ),
    ]);
  }

  Future<ReviewOutcome> Function(String memberId, ReviewInput input)? onReview;
  final List<(String, String, ReviewInput)> reviewCalls =
      <(String, String, ReviewInput)>[];
  final List<(String, String, String)> noteCalls = <(String, String, String)>[];

  @override
  Future<ReviewOutcome> review(
      String sessionId, String memberId, ReviewInput input) async {
    reviewCalls.add((sessionId, memberId, input));
    if (onReview != null) return onReview!(memberId, input);
    return ReviewOutcome(
        memberId: memberId,
        status: SessionStatus.confirmedPass,
        dpAwarded: 55,
        marksAwarded: 5);
  }

  Future<AcademyOutcome> Function(String memberId, AcademyInput input)?
      onAcademy;
  final List<(String, String, AcademyInput)> academyCalls =
      <(String, String, AcademyInput)>[];

  @override
  Future<AcademyOutcome> recordAcademyResult(
      String sessionId, String memberId, AcademyInput input) async {
    academyCalls.add((sessionId, memberId, input));
    if (onAcademy != null) return onAcademy!(memberId, input);
    return AcademyOutcome(
      memberId: memberId,
      result: input.passed ? AcademyResult.pass : AcademyResult.fail,
      dpAwarded: input.passed ? 70 : 0,
      marksAwarded: input.passed ? 25 : 0,
      academyDp: input.passed ? 70 : 0,
      academyMarks: input.passed ? 25 : 0,
    );
  }

  Future<AcademyBulkOutcome> Function(List<AcademyEntry> entries)?
      onAcademyMany;
  final List<(String, List<AcademyEntry>)> academyBulkCalls =
      <(String, List<AcademyEntry>)>[];

  @override
  Future<AcademyBulkOutcome> recordAcademyResults(
      String sessionId, List<AcademyEntry> entries) async {
    academyBulkCalls.add((sessionId, entries));
    if (onAcademyMany != null) return onAcademyMany!(entries);
    return AcademyBulkOutcome(<AcademyBulkItem>[
      for (final e in entries)
        AcademyBulkItem(
          memberId: e.memberId,
          outcome: AcademyOutcome(
              memberId: e.memberId,
              result: e.passed ? AcademyResult.pass : AcademyResult.fail),
        ),
    ]);
  }

  AttitudeQuota quota = const AttitudeQuota(
    date: '2026-03-04',
    day: QuotaPart(limit: 12, used: 3, remaining: 9),
    month: QuotaPart(limit: 120, used: 50, remaining: 70),
  );
  int quotaCalls = 0;

  @override
  Future<AttitudeQuota> attitudeQuota() async {
    quotaCalls++;
    return quota;
  }

  @override
  Future<void> saveNote(String sessionId, String memberId, String note) async {
    noteCalls.add((sessionId, memberId, note));
  }

  Future<HistoryPage> Function(HistoryQuery query)? onHistory;
  final List<HistoryQuery> historyCalls = <HistoryQuery>[];

  @override
  Future<HistoryPage> history(HistoryQuery query) async {
    historyCalls.add(query);
    return onHistory == null
        ? const HistoryPage(items: <HistoryEntry>[])
        : onHistory!(query);
  }

  Future<List<RosterMember>> Function(String sessionId)? onRoster;
  int rosterCalls = 0;

  @override
  Future<List<RosterMember>> roster(String sessionId) async {
    rosterCalls++;
    return onRoster == null ? <RosterMember>[] : onRoster!(sessionId);
  }

  Future<List<CoachSession>> Function(DateTime day)? onDay;
  Future<List<CoachSession>> Function(DateTime day)? onWeek;
  final List<DateTime> days = <DateTime>[];
  final List<DateTime> weeks = <DateTime>[];

  @override
  Future<List<CoachSession>> sessionsOfWeek(DateTime day) async {
    weeks.add(day);
    return onWeek == null ? <CoachSession>[] : onWeek!(day);
  }

  @override
  Future<List<CoachSession>> sessionsOfDay(DateTime day) async {
    days.add(day);
    return onDay == null ? <CoachSession>[] : onDay!(day);
  }
}
