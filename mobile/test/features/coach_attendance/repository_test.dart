import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/core/network/api_client.dart';
import 'package:hvp_forging/features/coach_attendance/data/coach_attendance_api.dart';
import 'package:hvp_forging/features/coach_attendance/data/coach_attendance_repository_impl.dart';
import 'package:hvp_forging/features/coach_attendance/domain/academy.dart';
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

  test('roster maps the recorded Academy result', () async {
    final (repo, _) = _repo((_) => okEnvelope(<Object>[
          <String, dynamic>{
            'memberId': 'm1',
            'memberCode': 'HV1',
            'fullName': 'An',
            'status': 'CONFIRMED_PASS',
            'academyResult': 'PASS',
          },
          <String, dynamic>{
            'memberId': 'm2',
            'memberCode': 'HV2',
            'fullName': 'Bình',
            'status': 'CONFIRMED_PASS',
            'academyResult': 'FAIL',
          },
          <String, dynamic>{
            'memberId': 'm3',
            'memberCode': 'HV3',
            'fullName': 'Cường',
            'status': 'CONFIRMED_PASS',
            'academyResult': null,
          },
        ]));
    final result = await repo.roster('s1');
    expect(result.map((m) => m.academyResult), <AcademyResult?>[
      AcademyResult.pass,
      AcademyResult.fail,
      null,
    ]);
    expect(result.map(canRecordAcademy), <bool>[false, true, true]);
  });

  test('recordAcademyResult puts the verdict and maps the outcome', () async {
    final (repo, adapter) = _repo((_) => okEnvelope(<String, dynamic>{
          'memberId': 'm1',
          'academyResult': 'PASS',
          'academyNote': 'Tốt',
          'dpAwarded': 75,
          'marksAwarded': 30,
          'academyDp': 70,
          'academyMarks': 25,
          'warnings': <Object>[
            <String, dynamic>{
              'code': 'DAILY_LIMIT_REACHED',
              'message': 'Hết lượt'
            },
          ],
        }));
    final out = await repo.recordAcademyResult(
        's1', 'm1', const AcademyInput(passed: true, note: 'Tốt'));
    final request = adapter.requests.single;
    expect(request.method, 'PUT');
    expect(request.path, '/coach/sessions/s1/attendances/m1/academy-result');
    expect(request.data, <String, dynamic>{'passed': true, 'note': 'Tốt'});
    expect(out.result, AcademyResult.pass);
    expect((out.dpAwarded, out.marksAwarded), (75, 30));
    expect((out.academyDp, out.academyMarks), (70, 25));
    expect(out.warnings, <String>['Hết lượt']);
  });

  test('recordAcademyResult leaves an untouched note out', () async {
    final (repo, adapter) = _repo((_) => okEnvelope(<String, dynamic>{
          'memberId': 'm1',
          'academyResult': 'FAIL',
        }));
    final out = await repo.recordAcademyResult(
        's1', 'm1', const AcademyInput(passed: false));
    expect(adapter.requests.single.data, <String, dynamic>{'passed': false});
    expect(out.result, AcademyResult.fail);
    expect(out.academyDp, 0);
  });

  test('recordAcademyResults posts one result per learner', () async {
    final (repo, adapter) = _repo((_) => okEnvelope(<String, dynamic>{
          'sessionId': 's1',
          'results': <Object>[
            <String, dynamic>{
              'memberId': 'm1',
              'outcome': 'RECORDED',
              'result': <String, dynamic>{
                'memberId': 'm1',
                'academyResult': 'PASS'
              },
            },
            <String, dynamic>{
              'memberId': 'm2',
              'outcome': 'RECORDED',
              'result': <String, dynamic>{
                'memberId': 'm2',
                'academyResult': 'FAIL'
              },
            },
            <String, dynamic>{
              'memberId': 'm3',
              'outcome': 'SKIPPED',
              'error': <String, dynamic>{
                'code': 'ACADEMY_NOT_CONFIRMED',
                'message': 'Chưa xác nhận Đạt'
              },
            },
          ],
          'summary': <String, dynamic>{'total': 3, 'recorded': 2, 'skipped': 1},
        }));
    final out = await repo.recordAcademyResults('s1', const <AcademyEntry>[
      AcademyEntry(memberId: 'm1', passed: true),
      AcademyEntry(memberId: 'm2', passed: false, note: 'Cần ôn'),
      AcademyEntry(memberId: 'm3', passed: true),
    ]);
    final request = adapter.requests.single;
    expect(request.method, 'POST');
    expect(request.path, '/coach/sessions/s1/academy-results/bulk');
    expect(request.data, <String, dynamic>{
      'results': <Map<String, dynamic>>[
        <String, dynamic>{'memberId': 'm1', 'passed': true},
        <String, dynamic>{'memberId': 'm2', 'passed': false, 'note': 'Cần ôn'},
        <String, dynamic>{'memberId': 'm3', 'passed': true},
      ],
    });
    expect((out.recorded, out.skipped, out.passed, out.failed), (2, 1, 1, 1));
    expect(out.items.last.error, 'Chưa xác nhận Đạt');
    expect(out.needsAttention, isTrue);
  });

  test('a final pass and an unconfirmed learner are refused with a reason', () {
    expect(
        academyBlockReason(
            sampleMember('a', status: SessionStatus.confirmedPass)),
        isNull);
    expect(
        academyBlockReason(sampleMember('a',
            status: SessionStatus.confirmedPass, academy: AcademyResult.fail)),
        isNull);
    expect(
        academyBlockReason(sampleMember('a',
            status: SessionStatus.confirmedPass, academy: AcademyResult.pass)),
        contains('Đã Đạt'));
    for (final status in <SessionStatus>[
      SessionStatus.awaitingCoach,
      SessionStatus.confirmedFail,
      SessionStatus.absent,
    ]) {
      expect(academyBlockReason(sampleMember('a', status: status)),
          contains('đã được xác nhận Đạt'));
    }
  });

  test('takesAcademyResult covers Academy and exam sessions only', () {
    expect(takesAcademyResult(sampleSession('a')), isFalse);
    expect(takesAcademyResult(sampleSession('a', exam: true)), isTrue);
  });

  test('attitudeQuota reads what is left of my grants', () async {
    final (repo, adapter) = _repo((_) => okEnvelope(<String, dynamic>{
          'date': '2026-03-04',
          'day': <String, dynamic>{'limit': 12, 'used': 12, 'remaining': 0},
          'month': <String, dynamic>{'limit': 120, 'used': 50, 'remaining': 70},
        }));
    final quota = await repo.attitudeQuota();
    expect(adapter.requests.single.method, 'GET');
    expect(adapter.requests.single.path, '/coach/attitude-quota');
    expect((quota.day.used, quota.day.remaining, quota.month.remaining),
        (12, 0, 70));
    expect(quota.canGrant, isFalse);
    expect(quota.exhaustedMessage, contains('hôm nay'));
    expect(quota.summary, 'Còn 0/12 lượt hôm nay · 70/120 lượt tháng này');
  });

  test('attitudeQuota says which counter ran out', () {
    const day = QuotaPart(limit: 12, used: 3, remaining: 9);
    const month = QuotaPart(limit: 120, used: 120, remaining: 0);
    const monthOut = AttitudeQuota(date: '2026-03-04', day: day, month: month);
    expect(monthOut.canGrant, isFalse);
    expect(monthOut.exhaustedMessage, contains('trong tháng'));
    const ok = AttitudeQuota(
        date: '2026-03-04',
        day: day,
        month: QuotaPart(limit: 120, used: 5, remaining: 115));
    expect(ok.canGrant, isTrue);
    expect(ok.exhaustedMessage, isNull);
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
