import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/network_providers.dart';
import '../../auth/presentation/providers/auth_controller.dart';
import '../data/coach_attendance_api.dart';
import '../data/coach_attendance_repository_impl.dart';
import '../domain/coach_attendance_repository.dart';
import '../domain/coach_session.dart';

/// Tests override this with a fake repository.
final coachAttendanceRepositoryProvider = Provider<CoachAttendanceRepository>(
  (ref) => CoachAttendanceRepositoryImpl(
      CoachAttendanceApi(ref.watch(apiClientProvider))),
);

/// My sessions of one local day (date-only value).
final coachDaySessionsProvider =
    FutureProvider.autoDispose.family<List<CoachSession>, DateTime>((ref, day) {
  ref.watch(currentUserIdProvider);
  return ref.watch(coachAttendanceRepositoryProvider).sessionsOfDay(day);
});
