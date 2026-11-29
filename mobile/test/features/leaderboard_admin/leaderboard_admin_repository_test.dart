import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/core/config/app_config.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/core/network/api_client.dart';
import 'package:hvp_forging/core/network/dio_factory.dart';
import 'package:hvp_forging/core/storage/token_store.dart';
import 'package:hvp_forging/features/leaderboard/domain/leaderboard.dart';
import 'package:hvp_forging/features/leaderboard/domain/season_results.dart';
import 'package:hvp_forging/features/leaderboard_admin/data/leaderboard_admin_api.dart';
import 'package:hvp_forging/features/leaderboard_admin/data/leaderboard_admin_repository_impl.dart';
import 'package:hvp_forging/features/leaderboard_admin/domain/leaderboard_admin.dart';
import 'package:hvp_forging/features/leaderboard_admin/domain/leaderboard_admin_rules.dart';

import '../../helpers/scripted_adapter.dart';

const AppConfig _config =
    AppConfig(apiBaseUrl: 'http://test.local/api/v1', tenantCode: 'hvp');

({LeaderboardAdminRepositoryImpl repo, ScriptedAdapter adapter}) _build(
    ResponseBody Function(RequestOptions) handler) {
  final dio = createApiDio(
    config: _config,
    tokens: MemoryTokenStore(
        const StoredTokens(accessToken: 'a', refreshToken: 'r')),
  );
  final adapter = ScriptedAdapter(handler);
  dio.httpClientAdapter = adapter;
  return (
    repo: LeaderboardAdminRepositoryImpl(LeaderboardAdminApi(ApiClient(dio))),
    adapter: adapter,
  );
}

Map<String, dynamic> _season({String status = 'CLOSED'}) => <String, dynamic>{
      'id': 's1',
      'year': 2026,
      'status': status,
      'prizes': <String, dynamic>{'top1': 'Găng tay', 'top2': null},
      'winnersCount': 12,
      'pendingCount': 3,
    };

void main() {
  test('reads the seasons with their counts', () async {
    final t = _build((o) => okEnvelope(<dynamic>[_season()]));

    final season = (await t.repo.seasons()).single;

    expect(t.adapter.requests.single.method, 'GET');
    expect(t.adapter.requests.single.path, '/admin/leaderboard/seasons');
    expect(season.year, 2026);
    expect(season.status, SeasonStatus.closed);
    expect(season.prizes.top1, 'Găng tay');
    expect(season.winnersCount, 12);
    expect(season.pendingCount, 3);
  });

  test('saves all four prizes with a trimmed reason', () async {
    final t = _build((o) => okEnvelope(_season(status: 'ACTIVE')));

    await t.repo
        .savePrizes(2027, const SeasonPrizes(top1: 'Găng tay'), '  Công bố  ');

    final request = t.adapter.requests.single;
    expect(request.method, 'PUT');
    expect(request.path, '/admin/leaderboard/seasons/2027');
    expect(request.data, <String, dynamic>{
      'prizes': <String, dynamic>{
        'top1': 'Găng tay',
        'top2': null,
        'top3': null,
        'top10': null,
      },
      'reason': 'Công bố',
    });
  });

  test('reads the winners with their handover', () async {
    final t = _build((o) => okEnvelope(<String, dynamic>{
          'season': _season(),
          'items': <dynamic>[
            <String, dynamic>{
              'id': 'w1',
              'fullName': 'Nguyễn Văn An',
              'phone': '0911000001',
              'position': 1,
              'dpTotal': 5120,
              'prize': 'Găng tay',
              'prizeStatus': 'AWARDED',
              'awardedAt': '2027-01-03T02:00:00.000Z',
              'awardedByName': 'Quản Trị',
              'note': 'Trao tại quầy',
            },
          ],
        }));

    final result = await t.repo.winners(2026);

    expect(t.adapter.requests.single.path,
        '/admin/leaderboard/seasons/2026/winners');
    final winner = result.items.single;
    expect(winner.status, PrizeStatus.awarded);
    expect(winner.phone, '0911000001');
    expect(winner.awardedAt, DateTime.utc(2027, 1, 3, 2));
    expect(winner.note, 'Trao tại quầy');
  });

  test('marks a prize awarded with the note', () async {
    final t = _build((o) => okEnvelope(<String, dynamic>{}));

    await t.repo.award('w1', ' Đã trao ');

    final request = t.adapter.requests.single;
    expect(request.method, 'POST');
    expect(request.path, '/admin/leaderboard/winners/w1/award');
    expect(request.data, <String, dynamic>{'note': 'Đã trao'});
  });

  test('passes the server message of a refused save on', () async {
    final t = _build((o) => errorEnvelope(409, 'LEADERBOARD_SEASON_CLOSED',
        'Mùa giải đã chốt, không sửa được phần thưởng'));
    await expectLater(
      t.repo.savePrizes(2026, const SeasonPrizes(), 'Sửa'),
      throwsA(isA<ApiException>()
          .having((e) => e.code, 'code', 'LEADERBOARD_SEASON_CLOSED')),
    );
  });

  group('rules', () {
    test('treats blank fields as unannounced and trims the rest', () {
      final prizes = prizesFromInput(
          top1: '  Đai 🥇 ', top2: '', top3: '   ', top10: 'Áo');
      expect(prizes.top1, 'Đai 🥇');
      expect(prizes.top2, isNull);
      expect(prizes.top3, isNull);
      expect(announcedPrizes(prizes), 2);
      expect(samePrizes(prizes, prizes), isTrue);
      expect(samePrizes(prizes, const SeasonPrizes()), isFalse);
    });

    test('offers this year and the next one while they are missing', () {
      AdminSeason season(int year) =>
          AdminSeason(year: year, status: SeasonStatus.active);
      expect(creatableYears(<AdminSeason>[], 2026), <int>[2026, 2027]);
      expect(creatableYears(<AdminSeason>[season(2026)], 2026), <int>[2027]);
      expect(
        creatableYears(<AdminSeason>[season(2026), season(2027)], 2026),
        isEmpty,
      );
    });
  });
}
