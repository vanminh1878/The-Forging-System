import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/core/config/app_config.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/core/network/api_client.dart';
import 'package:hvp_forging/core/network/dio_factory.dart';
import 'package:hvp_forging/core/storage/token_store.dart';
import 'package:hvp_forging/features/leaderboard/data/leaderboard_api.dart';
import 'package:hvp_forging/features/leaderboard/data/leaderboard_repository_impl.dart';
import 'package:hvp_forging/features/leaderboard/domain/leaderboard.dart';
import 'package:hvp_forging/features/leaderboard/domain/season_results.dart';

import '../../helpers/scripted_adapter.dart';

const AppConfig _config =
    AppConfig(apiBaseUrl: 'http://test.local/api/v1', tenantCode: 'hvp');

({LeaderboardRepositoryImpl repo, ScriptedAdapter adapter}) _build(
    ResponseBody Function(RequestOptions) handler) {
  final dio = createApiDio(
    config: _config,
    tokens: MemoryTokenStore(
        const StoredTokens(accessToken: 'a', refreshToken: 'r')),
  );
  final adapter = ScriptedAdapter(handler);
  dio.httpClientAdapter = adapter;
  return (
    repo: LeaderboardRepositoryImpl(LeaderboardApi(ApiClient(dio))),
    adapter: adapter,
  );
}

Map<String, dynamic> _board({Object? me}) => <String, dynamic>{
      'season': <String, dynamic>{'year': 2026, 'status': 'ACTIVE'},
      'top': 50,
      'totalRanked': 37,
      'items': <dynamic>[
        <String, dynamic>{
          'position': 1,
          'memberId': 'm1',
          'fullName': 'Nguyễn Văn An',
          'avatarUrl': null,
          'rank': <String, dynamic>{
            'code': 'THE_FORGED',
            'name': 'Người được tôi luyện'
          },
          'dpTotal': 5120,
          'isMe': false,
        },
        <String, dynamic>{
          'position': 2,
          'memberId': 'm2',
          'fullName': 'Trần Thị Bình',
          'avatarUrl': '/uploads/a.jpg',
          'rank': null,
          'dpTotal': 4300,
          'isMe': true,
        },
      ],
      'me': me,
    };

void main() {
  test('reads the current board with the documented path and size', () async {
    final t = _build((o) => okEnvelope(
        _board(me: <String, dynamic>{'position': 2, 'dpTotal': 4300})));

    final board = (await t.repo.currentBoard())!;

    final request = t.adapter.requests.single;
    expect(request.method, 'GET');
    expect(request.path, '/leaderboard/dp');
    expect(request.queryParameters, <String, dynamic>{'top': 50});
    expect(board.year, 2026);
    expect(board.status, SeasonStatus.active);
    expect(board.totalRanked, 37);
    expect(board.items.first.rankName, 'Người được tôi luyện');
    expect(board.items.last.rankName, isNull);
    expect(board.items.last.avatarUrl, '/uploads/a.jpg');
    expect(board.items.last.isMe, isTrue);
    expect(board.me?.position, 2);
    expect(board.me?.dpTotal, 4300);
  });

  test('has no place of its own when the server sends none', () async {
    final t = _build((o) => okEnvelope(_board()));
    expect((await t.repo.currentBoard())!.me, isNull);
  });

  test('treats a year without a season as no board', () async {
    final t = _build((o) => errorEnvelope(
        404, 'LEADERBOARD_SEASON_NOT_FOUND', 'Chưa có mùa giải năm 2027'));
    expect(await t.repo.currentBoard(), isNull);
  });

  test('reads the seasons with their prizes', () async {
    final t = _build((o) => okEnvelope(<dynamic>[
          <String, dynamic>{
            'year': 2026,
            'status': 'CLOSED',
            'prizes': <String, dynamic>{
              'top1': 'Găng tay',
              'top2': null,
              'top3': null,
              'top10': 'Áo',
            },
          },
        ]));

    final season = (await t.repo.seasons()).single;

    expect(t.adapter.requests.single.path, '/leaderboard/seasons');
    expect(season.status, SeasonStatus.closed);
    expect(season.prizes.top1, 'Găng tay');
    expect(season.prizes.top2, isNull);
    expect(season.prizes.top10, 'Áo');
  });

  test('reads the winners of a season and my own prize', () async {
    final t = _build((o) => okEnvelope(<String, dynamic>{
          'season': <String, dynamic>{
            'year': 2026,
            'status': 'CLOSED',
            'prizes': <String, dynamic>{'top1': 'Găng tay'},
          },
          'items': <dynamic>[
            <String, dynamic>{
              'position': 1,
              'memberId': 'm1',
              'fullName': 'Nguyễn Văn An',
              'avatarUrl': null,
              'dpTotal': 5120,
              'prize': 'Găng tay',
              'isMe': true,
            },
          ],
          'me': <String, dynamic>{
            'position': 1,
            'dpTotal': 5120,
            'prize': 'Găng tay',
            'prizeStatus': 'AWARDED',
          },
        }));

    final results = await t.repo.results(2026);

    expect(t.adapter.requests.single.path, '/leaderboard/seasons/2026/winners');
    expect(results.items.single.prize, 'Găng tay');
    expect(results.items.single.isMe, isTrue);
    expect(results.me?.status, PrizeStatus.awarded);
  });

  test('passes other errors on', () async {
    final t = _build(
        (o) => errorEnvelope(403, 'FORBIDDEN', 'Bạn không có quyền xem'));
    await expectLater(
      t.repo.currentBoard(),
      throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 403)),
    );
  });
}
