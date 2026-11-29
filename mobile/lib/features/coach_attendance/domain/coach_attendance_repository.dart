import 'coach_session.dart';

/// What the coach attendance screens need from the backend.
abstract class CoachAttendanceRepository {
  /// `GET /coach/sessions?view=day&date`: my sessions of one local day.
  Future<List<CoachSession>> sessionsOfDay(DateTime day);
}
