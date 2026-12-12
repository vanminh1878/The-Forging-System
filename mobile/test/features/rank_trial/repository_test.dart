import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/core/config/app_config.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/core/network/api_client.dart';
import 'package:hvp_forging/core/network/dio_factory.dart';
import 'package:hvp_forging/core/storage/token_store.dart';
import 'package:hvp_forging/features/rank_trial/data/rank_trial_api.dart';
import 'package:hvp_forging/features/rank_trial/data/rank_trial_repository_impl.dart';
import 'package:hvp_forging/features/rank_trial/domain/rank_trial.dart';

import '../../helpers/scripted_adapter.dart';

({RankTrialRepositoryImpl repo, ScriptedAdapter adapter}) _build(
  ResponseBody Function(RequestOptions) handler,
) {
  final dio = createApiDio(
    config: const AppConfig(
        apiBaseUrl: 'http://test.local/api/v1', tenantCode: 'hvp'),
    tokens: MemoryTokenStore(
        const StoredTokens(accessToken: 'a', refreshToken: 'r')),
  );
  final adapter = ScriptedAdapter(handler);
  dio.httpClientAdapter = adapter;
  return (
    repo: RankTrialRepositoryImpl(RankTrialApi(ApiClient(dio))),
    adapter: adapter,
  );
}

Map<String, dynamic> _raw({String status = 'PENDING', String role = 'ADMIN'}) =>
    <String, dynamic>{
      'id': 'trial-1',
      'memberId': 'member-1',
      'memberName': 'Nguyễn Văn An',
      'targetRankName': 'The Legacy',
      'targetRankOrder': 7,
      'status': status,
      'approverRole': role,
      'requestedAt': '2026-03-01T02:00:00.000Z',
      'evaluatedAt': null,
      'resultNote': null,
      'eligibilitySnapshot': <String, dynamic>{
        'dp': 30000,
        'monthsIn': 12.5,
        'rank': 'The Unbroken',
      },
    };

void main() {
  test('RT-05 openQueue asks for open requests of one page and maps them',
      () async {
    final t = _build((_) => okEnvelope(
          <dynamic>[_raw()],
          meta: <String, dynamic>{
            'page': 2,
            'limit': 20,
            'total': 21,
            'totalPages': 2,
          },
        ));

    final page = await t.repo.openQueue(page: 2);

    final request = t.adapter.requests.single;
    expect(request.method, 'GET');
    expect(request.path, '/rank-trials');
    expect(request.queryParameters,
        <String, dynamic>{'status': 'OPEN', 'page': 2, 'limit': 20});
    expect((page.page, page.totalPages, page.total), (2, 2, 21));
    final item = page.items.single;
    expect(item.memberName, 'Nguyễn Văn An');
    expect(item.targetRankOrder, 7);
    expect(item.status, RankTrialStatus.pending);
    expect(item.approverRole, RankTrialApprover.admin);
    expect(item.currentRankName, 'The Unbroken');
    expect(item.dp, 30000);
    expect(item.monthsInRank, 12.5);
    expect(item.requestedAt, DateTime.utc(2026, 3, 1, 2));
    expect(item.evaluatedAt, isNull);
  });

  test('RT-07 openQueue narrows by approver role on the server', () async {
    final t = _build((_) => okEnvelope(<dynamic>[]));

    await t.repo.openQueue(approver: RankTrialApprover.admin);

    expect(t.adapter.requests.single.queryParameters['approverRole'], 'ADMIN');
  });

  test('the ladder maps what each rank asks for', () async {
    final t = _build((_) => okEnvelope(<dynamic>[
          <String, dynamic>{
            'id': 'r6',
            'rankOrder': 6,
            'nameEn': 'THE UNBROKEN',
            'dpThreshold': 15000,
            'minActiveMonths': 0,
          },
        ]));

    final ladder = await t.repo.ladder();

    expect(t.adapter.requests.single.method, 'GET');
    expect(t.adapter.requests.single.path, '/ranks');
    final rank = ladder.single;
    expect((rank.order, rank.name, rank.dpThreshold, rank.minActiveMonths),
        (6, 'THE UNBROKEN', 15000, 0));
  });

  test('a request without a snapshot keeps the standing empty', () async {
    final t = _build((_) => okEnvelope(<String, dynamic>{
          ..._raw(status: 'PASSED', role: 'COACH'),
          'eligibilitySnapshot': null,
          'resultNote': 'Kỹ thuật tốt',
        }));

    final item = await t.repo.detail('trial-1');

    expect(t.adapter.requests.single.path, '/rank-trials/trial-1');
    expect(item.dp, isNull);
    expect(item.monthsInRank, isNull);
    expect(item.currentRankName, isNull);
    expect(item.status, RankTrialStatus.passed);
    expect(item.resultNote, 'Kỹ thuật tốt');
  });

  test('RT-06 decide posts the result with a trimmed note', () async {
    final t = _build((_) => okEnvelope(<String, dynamic>{'status': 'PASSED'}));

    await t.repo
        .decide('trial-1', RankTrialDecision.pass, note: '  Đạt yêu cầu  ');

    final request = t.adapter.requests.single;
    expect(request.method, 'POST');
    expect(request.path, '/rank-trials/trial-1/decision');
    expect(request.data,
        <String, dynamic>{'result': 'PASS', 'note': 'Đạt yêu cầu'});
  });

  test('RT-08 decide omits a blank note', () async {
    final t = _build((_) => okEnvelope(<String, dynamic>{'status': 'FAILED'}));

    await t.repo.decide('trial-1', RankTrialDecision.fail, note: '   ');

    expect(t.adapter.requests.single.data, <String, dynamic>{'result': 'FAIL'});
  });

  for (final (status, code) in <(int, String)>[
    (403, 'FORBIDDEN'),
    (404, 'NOT_FOUND'),
    (409, 'TRIAL_ALREADY_DECIDED'),
    (422, 'GATES_NOT_MET'),
  ]) {
    test('decide surfaces $status $code', () async {
      final t = _build((_) => errorEnvelope(status, code, 'Thông báo lỗi'));

      await expectLater(
        t.repo.decide('trial-1', RankTrialDecision.pass),
        throwsA(isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', status)
            .having((e) => e.code, 'code', code)
            .having((e) => e.message, 'message', 'Thông báo lỗi')),
      );
    });
  }
}
