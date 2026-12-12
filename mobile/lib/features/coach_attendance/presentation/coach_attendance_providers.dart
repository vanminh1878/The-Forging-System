import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/api_exception.dart';
import '../../../core/error/error_mapper.dart';
import '../../../core/network/network_providers.dart';
import '../../../core/state/submit_notifier.dart';
import '../../auth/presentation/providers/auth_controller.dart';
import '../../schedule/domain/schedule_dates.dart';
import '../../schedule/presentation/providers/schedule_providers.dart'
    show scheduleTodayProvider;
import '../data/coach_attendance_api.dart';
import '../data/coach_attendance_repository_impl.dart';
import '../domain/academy.dart';
import '../domain/coach_attendance_repository.dart';
import '../domain/coach_session.dart';
import '../domain/history.dart';
import '../domain/roster_member.dart';

/// Tests override this with a fake repository.
final coachAttendanceRepositoryProvider = Provider<CoachAttendanceRepository>(
  (ref) => CoachAttendanceRepositoryImpl(
      CoachAttendanceApi(ref.watch(apiClientProvider))),
);

/// The day picked in the week view; its week is the one on screen.
class CoachWeekDayNotifier extends Notifier<DateTime> {
  @override
  DateTime build() {
    ref.watch(currentUserIdProvider); // a new account starts on today
    return ref.watch(scheduleTodayProvider);
  }

  void select(DateTime day) => state = dateOnly(day);

  /// Previous (-1) or next (+1) week, staying on the same weekday.
  void shiftWeek(int delta) => state = shiftWeeks(state, delta);

  void goToday() => state = ref.read(scheduleTodayProvider);
}

final coachWeekDayProvider =
    NotifierProvider<CoachWeekDayNotifier, DateTime>(CoachWeekDayNotifier.new);

/// My sessions of one week, keyed by its Monday.
final coachWeekSessionsProvider = FutureProvider.autoDispose
    .family<List<CoachSession>, DateTime>((ref, monday) {
  ref.watch(currentUserIdProvider);
  return ref.watch(coachAttendanceRepositoryProvider).sessionsOfWeek(monday);
});

/// Everyone on one session; the screen filters it locally.
final coachRosterProvider = FutureProvider.autoDispose
    .family<List<RosterMember>, String>((ref, sessionId) {
  ref.watch(currentUserIdProvider);
  return ref.watch(coachAttendanceRepositoryProvider).roster(sessionId);
});

/// The filter of the session screen; each session starts on "all".
final rosterFilterProvider = StateProvider.autoDispose
    .family<RosterFilter, String>((ref, sessionId) => RosterFilter.all);

/// The learners picked on a session screen; null when not selecting.
final rosterSelectionProvider = StateProvider.autoDispose
    .family<Set<String>?, String>((ref, sessionId) => null);

/// Progress and refusal of the review being saved.
final reviewSubmitProvider =
    NotifierProvider<SubmitNotifier, SubmitState>(SubmitNotifier.new);

/// A result picked on screen and not saved yet.
class AcademyDraft {
  const AcademyDraft({required this.passed, this.note = ''});

  final bool passed;
  final String note;
}

/// The results tab of one session: what was picked, and the save in progress.
class AcademyForm {
  const AcademyForm({
    this.drafts = const <String, AcademyDraft>{},
    this.submitting = false,
    this.error,
  });

  final Map<String, AcademyDraft> drafts;
  final bool submitting;
  final String? error;
}

/// Kept while the app runs, so switching tabs or leaving the screen does not
/// lose what the coach has picked.
class AcademyFormNotifier extends FamilyNotifier<AcademyForm, String> {
  @override
  AcademyForm build(String arg) {
    ref.watch(currentUserIdProvider);
    return const AcademyForm();
  }

  /// Picks a result; picking the same one again takes it back.
  void pick(String memberId, bool passed) {
    final drafts = <String, AcademyDraft>{...state.drafts};
    final current = drafts[memberId];
    if (current?.passed == passed) {
      drafts.remove(memberId);
    } else {
      drafts[memberId] =
          AcademyDraft(passed: passed, note: current?.note ?? '');
    }
    state = AcademyForm(drafts: drafts, submitting: state.submitting);
  }

  void note(String memberId, String note) {
    final current = state.drafts[memberId];
    if (current == null) return;
    state = AcademyForm(
      drafts: <String, AcademyDraft>{
        ...state.drafts,
        memberId: AcademyDraft(passed: current.passed, note: note),
      },
      submitting: state.submitting,
      error: state.error,
    );
  }

  /// Saves [entries]. Null when refused: the picks stay and [AcademyForm.error]
  /// says why.
  Future<AcademyBulkOutcome?> save(List<AcademyEntry> entries) async {
    if (state.submitting) return null;
    state = AcademyForm(drafts: state.drafts, submitting: true);
    try {
      final outcome = await ref
          .read(coachAttendanceRepositoryProvider)
          .recordAcademyResults(arg, entries);
      state = const AcademyForm();
      return outcome;
    } on ApiException catch (e) {
      state = AcademyForm(drafts: state.drafts, error: e.message);
    } catch (e) {
      state = AcademyForm(drafts: state.drafts, error: errorMessage(e));
    }
    return null;
  }
}

final academyFormProvider =
    NotifierProvider.family<AcademyFormNotifier, AcademyForm, String>(
        AcademyFormNotifier.new);

/// What is left of my attitude grants today and this month.
final attitudeQuotaProvider = FutureProvider.autoDispose<AttitudeQuota>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(coachAttendanceRepositoryProvider).attitudeQuota();
});

/// The current instant; tests pin it to open or close a session for review.
final coachClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// The filter of the history tab; a new filter starts on page 1.
class CoachHistoryQueryNotifier extends Notifier<HistoryQuery> {
  @override
  HistoryQuery build() {
    ref.watch(currentUserIdProvider);
    return const HistoryQuery();
  }

  void setStatus(HistoryStatus status) =>
      state = HistoryQuery(status: status, from: state.from, to: state.to);

  void setRange(DateTime? from, DateTime? to) =>
      state = HistoryQuery(status: state.status, from: from, to: to);

  void setPage(int page) => state = HistoryQuery(
      status: state.status, from: state.from, to: state.to, page: page);

  void clear() => state = const HistoryQuery();
}

final coachHistoryQueryProvider =
    NotifierProvider<CoachHistoryQueryNotifier, HistoryQuery>(
        CoachHistoryQueryNotifier.new);

final coachHistoryProvider =
    FutureProvider.autoDispose.family<HistoryPage, HistoryQuery>((ref, query) {
  ref.watch(currentUserIdProvider);
  return ref.watch(coachAttendanceRepositoryProvider).history(query);
});

/// Reloads everything a review changes.
void refreshAfterReview(WidgetRef ref, String sessionId) {
  ref.invalidate(coachRosterProvider(sessionId));
  ref.invalidate(coachDaySessionsProvider);
  ref.invalidate(coachWeekSessionsProvider);
  ref.invalidate(coachHistoryProvider);
  ref.invalidate(attitudeQuotaProvider);
}

/// My sessions of one local day (date-only value).
final coachDaySessionsProvider =
    FutureProvider.autoDispose.family<List<CoachSession>, DateTime>((ref, day) {
  ref.watch(currentUserIdProvider);
  return ref.watch(coachAttendanceRepositoryProvider).sessionsOfDay(day);
});
