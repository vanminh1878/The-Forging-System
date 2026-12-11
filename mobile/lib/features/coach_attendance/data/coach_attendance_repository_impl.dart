import '../../../core/utils/json_utils.dart';
import '../../schedule/domain/schedule_dates.dart';
import '../domain/academy.dart';
import '../domain/coach_attendance_repository.dart';
import '../domain/coach_session.dart';
import '../domain/history.dart';
import '../domain/review.dart';
import '../domain/roster_member.dart';
import 'coach_attendance_api.dart';
import 'coach_attendance_dto.dart';

class CoachAttendanceRepositoryImpl implements CoachAttendanceRepository {
  CoachAttendanceRepositoryImpl(this._api);

  final CoachAttendanceApi _api;

  @override
  Future<List<CoachSession>> sessionsOfDay(DateTime day) async =>
      _sessions(view: 'day', day: day);

  @override
  Future<List<CoachSession>> sessionsOfWeek(DateTime day) async =>
      _sessions(view: 'week', day: day);

  @override
  Future<List<RosterMember>> roster(String sessionId) async =>
      (await _api.roster(sessionId))
          .dataList
          .map((x) => rosterMemberFromJson(asMap(x)))
          .toList(growable: false);

  @override
  Future<BulkOutcome> reviewMany(
          String sessionId, List<String> memberIds, ReviewInput input) async =>
      bulkOutcomeFromJson((await _api.reviewMany(sessionId, <String, dynamic>{
        'memberIds': memberIds,
        ...reviewInputToJson(input),
      }))
          .dataMap);

  @override
  Future<ReviewOutcome> review(
          String sessionId, String memberId, ReviewInput input) async =>
      reviewOutcomeFromJson(
          (await _api.review(sessionId, memberId, reviewInputToJson(input)))
              .dataMap);

  @override
  Future<void> saveNote(String sessionId, String memberId, String note) async {
    await _api.saveNote(sessionId, memberId, note);
  }

  @override
  Future<AcademyOutcome> recordAcademyResult(
          String sessionId, String memberId, AcademyInput input) async =>
      academyOutcomeFromJson((await _api.academyResult(
              sessionId, memberId, academyInputToJson(input)))
          .dataMap);

  @override
  Future<AcademyBulkOutcome> recordAcademyResults(
          String sessionId, List<AcademyEntry> entries) async =>
      academyBulkFromJson(
          (await _api.academyResults(sessionId, academyEntriesToJson(entries)))
              .dataMap);

  @override
  Future<AttitudeQuota> attitudeQuota() async =>
      attitudeQuotaFromJson((await _api.attitudeQuota()).dataMap);

  @override
  Future<HistoryPage> history(HistoryQuery query) async {
    final status = query.status.status;
    final from = query.from;
    final to = query.to;
    return historyPageFromEnvelope(await _api.history(<String, dynamic>{
      'page': query.page,
      if (status != null) 'status': status.wire,
      if (from != null) 'from': isoDay(from),
      if (to != null) 'to': isoDay(to),
    }));
  }

  Future<List<CoachSession>> _sessions(
      {required String view, required DateTime day}) async {
    final envelope = await _api.sessions(view: view, date: isoDay(day));
    return envelope.dataList
        .map((x) => coachSessionFromJson(asMap(x)))
        .toList(growable: false);
  }
}
