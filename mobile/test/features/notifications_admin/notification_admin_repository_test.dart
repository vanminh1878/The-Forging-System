import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/core/config/app_config.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/core/network/api_client.dart';
import 'package:hvp_forging/core/network/dio_factory.dart';
import 'package:hvp_forging/core/storage/token_store.dart';
import 'package:hvp_forging/features/notifications_admin/data/notification_admin_api.dart';
import 'package:hvp_forging/features/notifications_admin/data/notification_admin_repository_impl.dart';
import 'package:hvp_forging/features/notifications_admin/domain/broadcast.dart';
import 'package:hvp_forging/features/notifications_admin/domain/notification_template.dart';

import '../../helpers/scripted_adapter.dart';

const AppConfig _config =
    AppConfig(apiBaseUrl: 'http://test.local/api/v1', tenantCode: 'hvp');

(NotificationAdminRepositoryImpl, ScriptedAdapter) _repo(
    ScriptedAdapter adapter) {
  final dio = createApiDio(
    config: _config,
    tokens: MemoryTokenStore(
        const StoredTokens(accessToken: 'a', refreshToken: 'r')),
  );
  dio.httpClientAdapter = adapter;
  return (
    NotificationAdminRepositoryImpl(NotificationAdminApi(ApiClient(dio))),
    adapter
  );
}

void main() {
  test('getTemplates reads the admin list and maps the row', () async {
    final (repo, adapter) = _repo(ScriptedAdapter((o) => okEnvelope(<dynamic>[
          <String, dynamic>{
            'id': 't1',
            'eventType': 'SESSION_COMPLETED',
            'title': 'WORK DONE',
            'body': '+{dp} DP',
            'channels': <String>['PUSH', 'IN_APP'],
            'sendTime': null,
            'isEnabled': false,
            'dedupePeriod': 'NONE',
          },
        ])));

    final list = await repo.getTemplates();

    expect(adapter.requests.single.method, 'GET');
    expect(adapter.requests.single.path, '/admin/notifications/templates');
    expect(list.single.eventType, 'SESSION_COMPLETED');
    expect(list.single.title, 'WORK DONE');
    expect(list.single.body, '+{dp} DP');
    expect(list.single.isEnabled, isFalse);
  });

  test('updateTemplate puts the trimmed fields to the event', () async {
    final (repo, adapter) =
        _repo(ScriptedAdapter((o) => jsonResponse(204, <String, dynamic>{})));

    await repo.updateTemplate(
        'RANK_EARNED',
        const TemplateUpdate(
            title: '  Lên hạng ', body: ' {rank}\n ', isEnabled: true));

    final req = adapter.requests.single;
    expect(req.method, 'PUT');
    expect(req.path, '/admin/notifications/templates/RANK_EARNED');
    expect(req.data, <String, dynamic>{
      'title': 'Lên hạng',
      'body': '{rank}',
      'isEnabled': true,
    });
  });

  group('sendBroadcast', () {
    test('to everyone sends no branch or rank', () async {
      final (repo, adapter) = _repo(ScriptedAdapter((o) =>
          okEnvelope(<String, dynamic>{'id': 'n1', 'audienceCount': '12'})));

      final result = await repo.sendBroadcast(const BroadcastInput(
        scope: BroadcastScope.all,
        branchId: 'b1',
        rankId: 'r1',
        title: ' Nghỉ lễ ',
        body: ' Mai nghỉ. ',
      ));

      final req = adapter.requests.single;
      expect(req.method, 'POST');
      expect(req.path, '/admin/notifications/broadcast');
      expect(req.data, <String, dynamic>{
        'scope': 'all',
        'title': 'Nghỉ lễ',
        'body': 'Mai nghỉ.',
      });
      expect(result.audienceCount, 12);
    });

    test('to a branch or a rank sends only that id', () async {
      final (repo, adapter) = _repo(ScriptedAdapter((o) =>
          okEnvelope(<String, dynamic>{'id': 'n1', 'audienceCount': 0})));

      await repo.sendBroadcast(const BroadcastInput(
          scope: BroadcastScope.branch,
          branchId: 'b1',
          rankId: 'r1',
          title: 'Ab',
          body: 'Cd'));
      await repo.sendBroadcast(const BroadcastInput(
          scope: BroadcastScope.rank,
          branchId: 'b1',
          rankId: 'r1',
          title: 'Ab',
          body: 'Cd'));

      expect(adapter.requests.first.data, <String, dynamic>{
        'scope': 'branch',
        'branchId': 'b1',
        'title': 'Ab',
        'body': 'Cd'
      });
      expect(adapter.requests.last.data, <String, dynamic>{
        'scope': 'rank',
        'rankId': 'r1',
        'title': 'Ab',
        'body': 'Cd'
      });
    });
  });

  for (final (status, code) in <(int, String)>[
    (403, 'FORBIDDEN'),
    (400, 'VALIDATION_ERROR'),
    (404, 'NOT_FOUND'),
  ]) {
    test('a $status surfaces as ApiException $code', () async {
      final (repo, _) = _repo(
          ScriptedAdapter((o) => errorEnvelope(status, code, 'Không được.')));

      await expectLater(
        repo.updateTemplate('RANK_EARNED',
            const TemplateUpdate(title: 'Ab', body: 'Cd', isEnabled: true)),
        throwsA(isA<ApiException>()
            .having((e) => e.code, 'code', code)
            .having((e) => e.statusCode, 'status', status)),
      );
    });
  }
}
