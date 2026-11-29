import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/core/network/api_client.dart';
import 'package:hvp_forging/features/coach_attendance/data/coach_attendance_api.dart';
import 'package:hvp_forging/features/coach_attendance/data/coach_attendance_repository_impl.dart';
import 'package:hvp_forging/features/coach_attendance/domain/coach_session.dart';
import 'package:hvp_forging/features/coach_attendance/domain/roster_member.dart';
import 'package:hvp_forging/features/schedule/domain/schedule_models.dart';

import '../../helpers/scripted_adapter.dart';
import 'fixtures.dart';

(CoachAttendanceRepositoryImpl, ScriptedAdapter) _repo(
    ResponseBody Function(RequestOptions) handler) {
  final adapter = ScriptedAdapter(handler);
  final dio = Dio(BaseOptions(baseUrl: 'http://test/api/v1'))
    ..httpClientAdapter = adapter;
  return (
    CoachAttendanceRepositoryImpl(CoachAttendanceApi(ApiClient(dio))),
    adapter
  );
}

void main() {
  test('sessionsOfDay asks for one day and maps the cards', () async {
    final (repo, adapter) = _repo((_) => okEnvelope(<Object>[
          <String, dynamic>{
            'sessionId': 's1',
            'className': 'Boxing 2-4-6',
            'title': null,
            'sessionType': 'PT',
            'isExam': true,
            'status': 'CANCELLED',
            'startsAt': '2026-03-04T11:30:00.000Z',
            'endsAt': '2026-03-04T12:30:00.000Z',
            'date': '2026-03-04',
            'branch': <String, dynamic>{'id': 'b1', 'name': 'The Corner'},
            'lessonPlan': <String, dynamic>{'id': 'l1', 'title': 'Jab'},
            'counts': <String, dynamic>{
              'registered': 5,
              'checkedIn': 4,
              'reviewed': 2
            },
          },
        ]));
    final result = await repo.sessionsOfDay(coachToday);
    expect(adapter.requests.single.path, '/coach/sessions');
    expect(adapter.requests.single.queryParameters,
        <String, dynamic>{'view': 'day', 'date': '2026-03-04'});
    final s = result.single;
    expect(s.displayTitle, 'Boxing 2-4-6');
    expect(s.isCancelled, isTrue);
    expect(s.isExam, isTrue);
    expect(s.lessonPlanTitle, 'Jab');
    expect((s.registered, s.checkedIn, s.reviewed), (5, 4, 2));
    expect(s.pending, 3);
  });

  test('sessionsOfWeek asks for the week of a day', () async {
    final (repo, adapter) = _repo((_) => okEnvelope(<Object>[]));
    expect(await repo.sessionsOfWeek(coachToday), isEmpty);
    expect(adapter.requests.single.queryParameters,
        <String, dynamic>{'view': 'week', 'date': '2026-03-04'});
  });

  test('roster reads one session and maps the learners', () async {
    final (repo, adapter) = _repo((_) => okEnvelope(<Object>[
          <String, dynamic>{
            'memberId': 'm1',
            'memberCode': 'HVP0001',
            'fullName': 'An',
            'avatarUrl': null,
            'rank': <String, dynamic>{'order': 2, 'name': 'THE INITIATED'},
            'otherBranch': true,
            'status': 'CONFIRMED_FAIL',
            'checkinAt': '2026-03-04T11:02:00.000Z',
            'completionPercent': 40,
            'dpAwarded': 0,
            'coachNote': 'Cần cố gắng',
          },
          <String, dynamic>{
            'memberId': 'm2',
            'status': 'UPCOMING',
            'rank': null,
            'completionPercent': null,
          },
        ]));
    final result = await repo.roster('s1');
    expect(adapter.requests.single.path, '/coach/sessions/s1/roster');
    final first = result.first;
    expect(first.rankName, 'THE INITIATED');
    expect(first.status, SessionStatus.confirmedFail);
    expect((first.completionPercent, first.coachNote), (40, 'Cần cố gắng'));
    expect(first.isReviewed, isTrue);
    expect(first.canReview, isTrue);
    expect(result.last.hasCheckedIn, isFalse);
    expect(result.last.completionPercent, isNull);
    expect(RosterFilter.pending.apply(result), <RosterMember>[result.last]);
    expect(RosterFilter.reviewed.apply(result), <RosterMember>[first]);
  });

  test('a refusal becomes an ApiException', () async {
    final (repo, _) =
        _repo((_) => errorEnvelope(403, 'FORBIDDEN', 'Không đủ quyền'));
    expect(repo.sessionsOfDay(coachToday), throwsA(isA<ApiException>()));
  });

  test('day summary ignores cancelled sessions', () {
    final summary = CoachDaySummary.of(<CoachSession>[
      sampleSession('a', registered: 10, reviewed: 4),
      sampleSession('b', registered: 2, reviewed: 2),
      sampleSession('c', registered: 9, reviewed: 0, cancelled: true),
    ]);
    expect(summary.sessions, 2);
    expect(summary.learners, 12);
    expect(summary.reviewed, 6);
    expect(summary.pending, 6);
    expect(summary.progress, 0.5);
  });

  test('progress never leaves 0..1', () {
    expect(sampleSession('a', registered: 0, reviewed: 0).progress, 0);
    expect(sampleSession('a', registered: 2, reviewed: 3).progress, 1);
    expect(sampleSession('a', registered: 2, reviewed: 3).pending, 0);
  });
}
