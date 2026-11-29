import 'coach_session.dart';
import 'roster_member.dart';

/// What the coach attendance screens need from the backend.
abstract class CoachAttendanceRepository {
  /// `GET /coach/sessions?view=day&date`: my sessions of one local day.
  Future<List<CoachSession>> sessionsOfDay(DateTime day);

  /// `GET /coach/sessions?view=week&date`: Monday..Sunday of the week of [day].
  Future<List<CoachSession>> sessionsOfWeek(DateTime day);

  /// `GET /coach/sessions/:id/roster`: every learner of one of my sessions.
  Future<List<RosterMember>> roster(String sessionId);
}
