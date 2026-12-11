import 'academy.dart';
import 'coach_session.dart';
import 'history.dart';
import 'review.dart';
import 'roster_member.dart';

/// What the coach attendance screens need from the backend.
abstract class CoachAttendanceRepository {
  /// `GET /coach/sessions?view=day&date`: my sessions of one local day.
  Future<List<CoachSession>> sessionsOfDay(DateTime day);

  /// `GET /coach/sessions?view=week&date`: Monday..Sunday of the week of [day].
  Future<List<CoachSession>> sessionsOfWeek(DateTime day);

  /// `GET /coach/sessions/:id/roster`: every learner of one of my sessions.
  Future<List<RosterMember>> roster(String sessionId);

  /// `POST /coach/sessions/:id/attendances/bulk`: one verdict for many. At most
  /// 100 learners; those who cannot be reviewed come back as skipped.
  Future<BulkOutcome> reviewMany(
      String sessionId, List<String> memberIds, ReviewInput input);

  /// `PUT /coach/sessions/:id/attendances/:memberId`: one learner.
  Future<ReviewOutcome> review(
      String sessionId, String memberId, ReviewInput input);

  /// `PUT .../attendances/:memberId/note`: works on a passed session too; an
  /// empty text clears the note.
  Future<void> saveNote(String sessionId, String memberId, String note);

  /// `PUT .../attendances/:memberId/academy-result`: PASS or FAIL of one learner
  /// of an Academy / exam session.
  Future<AcademyOutcome> recordAcademyResult(
      String sessionId, String memberId, AcademyInput input);

  /// `POST /coach/sessions/:id/academy-results/bulk`: a result per learner (at
  /// most 100); those who cannot get one come back as skipped.
  Future<AcademyBulkOutcome> recordAcademyResults(
      String sessionId, List<AcademyEntry> entries);

  /// `GET /coach/attitude-quota`: what is left of my attitude grants.
  Future<AttitudeQuota> attitudeQuota();

  /// `GET /coach/attendance-history`: the reviews I recorded, newest first.
  Future<HistoryPage> history(HistoryQuery query);
}
