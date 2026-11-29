import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/features/auth/presentation/providers/auth_controller.dart';
import 'package:hvp_forging/features/leaderboard/domain/leaderboard.dart';
import 'package:hvp_forging/features/leaderboard/domain/season_results.dart';
import 'package:hvp_forging/features/leaderboard_admin/domain/leaderboard_admin.dart';
import 'package:hvp_forging/features/leaderboard_admin/domain/leaderboard_admin_repository.dart';
import 'package:hvp_forging/features/leaderboard_admin/presentation/leaderboard_admin_providers.dart';
import 'package:hvp_forging/features/leaderboard_admin/presentation/screens/admin_season_detail_screen.dart';
import 'package:hvp_forging/features/leaderboard_admin/presentation/screens/admin_seasons_screen.dart';

import '../../helpers/test_harness.dart';

class _FakeRepository implements LeaderboardAdminRepository {
  _FakeRepository({List<AdminSeason>? seasons, this.items = const []})
      : all = seasons ?? <AdminSeason>[_active, _closed];

  List<AdminSeason> all;
  List<AdminWinner> items;
  Future<void> Function()? onSave;
  Future<void> Function()? onAward;
  final List<(int, SeasonPrizes, String)> saved = [];
  final List<(String, String)> awarded = [];

  @override
  Future<List<AdminSeason>> seasons() async => all;

  @override
  Future<void> savePrizes(int year, SeasonPrizes prizes, String reason) async {
    await onSave?.call();
    saved.add((year, prizes, reason));
  }

  @override
  Future<AdminSeasonWinners> winners(int year) async => AdminSeasonWinners(
        season: all.firstWhere((s) => s.year == year),
        items: items,
      );

  @override
  Future<void> award(String winnerId, String note) async {
    await onAward?.call();
    awarded.add((winnerId, note));
  }
}

const AdminSeason _active = AdminSeason(
  year: 2027,
  status: SeasonStatus.active,
  prizes: SeasonPrizes(top1: 'Găng tay'),
);

const AdminSeason _closed = AdminSeason(
  year: 2026,
  status: SeasonStatus.closed,
  prizes: SeasonPrizes(top1: 'Đai', top10: 'Áo'),
  winnersCount: 2,
  pendingCount: 1,
);

const List<AdminWinner> _winners = <AdminWinner>[
  AdminWinner(
    id: 'w1',
    fullName: 'Nguyễn Văn An',
    phone: '0911000001',
    position: 1,
    dpTotal: 5120,
    prize: 'Đai',
    status: PrizeStatus.pending,
  ),
  AdminWinner(
    id: 'w2',
    fullName: 'Trần Thị Bình',
    position: 2,
    dpTotal: 4300,
    status: PrizeStatus.awarded,
    awardedByName: 'Quản Trị',
    note: 'Trao tại quầy',
  ),
];

Future<void> _pump(
  WidgetTester tester,
  _FakeRepository repo,
  Widget screen,
) async {
  await pumpHvp(
    tester,
    screen,
    overrides: [
      leaderboardAdminRepositoryProvider.overrideWithValue(repo),
      leaderboardYearProvider.overrideWithValue(2027),
      currentUserIdProvider.overrideWithValue('admin-1'),
    ],
  );
  await tester.pumpAndSettle();
}

Finder _field(String label) => find.widgetWithText(TextFormField, label);

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  group('season list', () {
    testWidgets('shows seasons, counts and the season that can be created',
        (tester) async {
      await _pump(tester, _FakeRepository(), const AdminSeasonsScreen());

      expect(find.text('Mùa 2027'), findsOneWidget);
      expect(find.text('ĐANG DIỄN RA'), findsOneWidget);
      expect(find.text('ĐÃ CHỐT'), findsOneWidget);
      expect(find.text('Phần thưởng: 2/4 nhóm hạng'), findsOneWidget);
      expect(find.text('2 người trúng thưởng · 1 chưa trao'), findsOneWidget);
      expect(find.text('TẠO MÙA 2028'), findsOneWidget);
      expect(find.text('TẠO MÙA 2027'), findsNothing);
    });

    testWidgets('offers to create the first season', (tester) async {
      await _pump(tester, _FakeRepository(seasons: <AdminSeason>[]),
          const AdminSeasonsScreen());
      expect(find.text('CHƯA CÓ MÙA GIẢI'), findsOneWidget);
      expect(find.text('TẠO MÙA 2027'), findsOneWidget);
    });
  });

  group('prizes', () {
    testWidgets('saves trimmed prizes after asking for a reason',
        (tester) async {
      final repo = _FakeRepository();
      await _pump(tester, repo, const AdminSeasonDetailScreen(year: 2027));

      // Nothing changed yet, so there is nothing to save.
      await _tapText(tester, 'LƯU PHẦN THƯỞNG');
      expect(find.text('XÁC NHẬN LƯU'), findsNothing);

      await tester.enterText(_field('Hạng 2'), '  Túi đấm  ');
      await tester.pump();
      await _tapText(tester, 'LƯU PHẦN THƯỞNG');

      await _tapText(tester, 'XÁC NHẬN LƯU');
      expect(find.text('Lý do gồm 3–500 ký tự.'), findsOneWidget);
      expect(repo.saved, isEmpty);

      await tester.enterText(_field('Lý do (bắt buộc)'), 'Thêm quà hạng nhì');
      await _tapText(tester, 'XÁC NHẬN LƯU');

      final (year, prizes, reason) = repo.saved.single;
      expect(year, 2027);
      expect(prizes.top1, 'Găng tay');
      expect(prizes.top2, 'Túi đấm');
      expect(prizes.top3, isNull);
      expect(reason, 'Thêm quà hạng nhì');
      expect(find.text('Đã lưu phần thưởng mùa 2027'), findsOneWidget);
    });

    testWidgets('keeps what was typed when saving fails', (tester) async {
      final repo = _FakeRepository()
        ..onSave = () async => throw const ApiException(
            code: 'LEADERBOARD_SEASON_CLOSED', message: 'Mùa giải đã chốt');
      await _pump(tester, repo, const AdminSeasonDetailScreen(year: 2027));

      await tester.enterText(_field('Hạng 3'), 'Áo HVP');
      await tester.pump();
      await _tapText(tester, 'LƯU PHẦN THƯỞNG');
      await tester.enterText(_field('Lý do (bắt buộc)'), 'Thêm quà');
      await _tapText(tester, 'XÁC NHẬN LƯU');

      expect(find.text('Mùa giải đã chốt'), findsOneWidget);
      expect(find.text('Thêm quà'), findsOneWidget);
      expect(find.text('Áo HVP'), findsOneWidget);
    });

    testWidgets('creates a new season without any prize', (tester) async {
      final repo = _FakeRepository(seasons: <AdminSeason>[_active]);
      await _pump(tester, repo, const AdminSeasonDetailScreen(year: 2028));

      await _tapText(tester, 'TẠO MÙA 2028');
      await tester.enterText(_field('Lý do (bắt buộc)'), 'Mở mùa sau');
      await _tapText(tester, 'XÁC NHẬN LƯU');

      expect(repo.saved.single.$1, 2028);
      expect(repo.saved.single.$2.isEmpty, isTrue);
    });

    testWidgets('limits every prize field to 200 characters', (tester) async {
      await _pump(
          tester, _FakeRepository(), const AdminSeasonDetailScreen(year: 2027));

      await tester.enterText(_field('Hạng 2'), 'a' * 250);
      await tester.pump();

      expect(find.text('a' * 200), findsOneWidget);
    });

    testWidgets('shows a closed season read only', (tester) async {
      await _pump(
          tester, _FakeRepository(), const AdminSeasonDetailScreen(year: 2026));

      expect(find.textContaining('không sửa được phần thưởng'), findsOneWidget);
      expect(find.text('LƯU PHẦN THƯỞNG'), findsNothing);
      expect(tester.widget<TextFormField>(_field('Hạng 1')).enabled, isFalse);
    });

    testWidgets('refuses a year that cannot be created', (tester) async {
      await _pump(
          tester, _FakeRepository(), const AdminSeasonDetailScreen(year: 2035));
      expect(find.text('KHÔNG CÓ MÙA GIẢI NÀY'), findsOneWidget);
    });
  });

  group('winners', () {
    Future<void> openWinners(WidgetTester tester, _FakeRepository repo,
        {int year = 2026}) async {
      await _pump(tester, repo, AdminSeasonDetailScreen(year: year));
      await tester.tap(find.text('TRÚNG THƯỞNG'));
      await tester.pumpAndSettle();
    }

    testWidgets('lists contacts, prizes and handovers', (tester) async {
      await openWinners(tester, _FakeRepository(items: _winners));

      expect(find.text('Còn 1 phần thưởng chưa trao.'), findsOneWidget);
      expect(find.text('0911000001'), findsOneWidget);
      expect(find.text('Chưa có phần thưởng'), findsOneWidget);
      expect(find.text('Trao bởi Quản Trị'), findsOneWidget);
      expect(find.text('Trao tại quầy'), findsOneWidget);
      expect(find.text('ĐÁNH DẤU ĐÃ TRAO'), findsOneWidget);
    });

    testWidgets('requires a note, warns, and sends the handover once',
        (tester) async {
      final pending = Completer<void>();
      final repo = _FakeRepository(items: _winners)
        ..onAward = () => pending.future;
      await openWinners(tester, repo);

      await _tapText(tester, 'ĐÁNH DẤU ĐÃ TRAO');
      expect(find.textContaining('không hoàn tác được'), findsOneWidget);
      await _tapText(tester, 'XÁC NHẬN ĐÃ TRAO');
      expect(find.text('Ghi chú trao quà gồm 3–500 ký tự.'), findsOneWidget);

      await tester.enterText(
          _field('Ghi chú trao quà (bắt buộc)'), 'Đã trao tại quầy');
      await tester.tap(find.text('XÁC NHẬN ĐÃ TRAO'));
      await tester.pump();
      // While the request runs the button is busy and cannot send it again.
      await tester.tap(find.text('XÁC NHẬN ĐÃ TRAO'), warnIfMissed: false);
      pending.complete();
      await tester.pumpAndSettle();

      expect(repo.awarded, <(String, String)>[('w1', 'Đã trao tại quầy')]);
      expect(
          find.text('Đã ghi nhận trao quà cho Nguyễn Văn An'), findsOneWidget);
    });

    testWidgets('explains a season that is not closed yet', (tester) async {
      await openWinners(tester, _FakeRepository(), year: 2027);

      expect(find.text('CHƯA CHỐT MÙA'), findsOneWidget);
      await tester.tap(find.text('XEM PHẦN THƯỞNG'));
      await tester.pumpAndSettle();
      expect(find.text('LƯU PHẦN THƯỞNG'), findsOneWidget);
    });
  });
}
