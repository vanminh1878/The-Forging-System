import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hvp_forging/app/role_redirect.dart';
import 'package:hvp_forging/app/route_paths.dart';
import 'package:hvp_forging/core/branch/branch.dart';
import 'package:hvp_forging/core/branch/branch_providers.dart';
import 'package:hvp_forging/core/design/hvp_text_styles.dart';
import 'package:hvp_forging/core/design/hvp_theme.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/core/widgets/entrance.dart';
import 'package:hvp_forging/features/auth/domain/auth_user.dart';
import 'package:hvp_forging/features/auth/presentation/providers/auth_controller.dart';
import 'package:hvp_forging/features/fighter_record/domain/rank_models.dart';
import 'package:hvp_forging/features/notifications/domain/app_notification.dart';
import 'package:hvp_forging/features/notifications/presentation/notification_providers.dart';
import 'package:hvp_forging/features/notifications_admin/domain/broadcast.dart';
import 'package:hvp_forging/features/notifications_admin/domain/notification_admin_repository.dart';
import 'package:hvp_forging/features/notifications_admin/domain/notification_template.dart';
import 'package:hvp_forging/features/notifications_admin/presentation/notification_admin_providers.dart';
import 'package:hvp_forging/features/notifications_admin/presentation/screens/admin_notifications_tab.dart';
import 'package:hvp_forging/features/notifications_admin/presentation/screens/broadcast_screen.dart';
import 'package:hvp_forging/features/notifications_admin/presentation/screens/template_edit_screen.dart';
import 'package:hvp_forging/features/notifications_admin/presentation/screens/template_list_screen.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/test_harness.dart';

class FakeAdminNotifications implements NotificationAdminRepository {
  FakeAdminNotifications({List<NotificationTemplate>? templates})
      : templates = templates ??
            <NotificationTemplate>[
              const NotificationTemplate(
                  eventType: 'SESSION_COMPLETED',
                  title: 'WORK DONE',
                  body: 'Bạn được +{dp} DP.',
                  isEnabled: true),
              const NotificationTemplate(
                  eventType: 'RANK_EARNED',
                  title: 'RANK EARNED',
                  body: 'Hạng mới: {rank}.',
                  isEnabled: false),
            ];

  List<NotificationTemplate> templates;
  ApiException? loadError;
  ApiException? saveError;
  ApiException? sendError;

  /// When set, saving / sending waits for it.
  Completer<void>? gate;
  int audience = 7;

  final List<(String, TemplateUpdate)> updates = <(String, TemplateUpdate)>[];
  final List<BroadcastInput> broadcasts = <BroadcastInput>[];

  @override
  Future<List<NotificationTemplate>> getTemplates() async {
    if (loadError != null) throw loadError!;
    return templates;
  }

  @override
  Future<void> updateTemplate(String eventType, TemplateUpdate update) async {
    updates.add((eventType, update));
    await gate?.future;
    if (saveError != null) throw saveError!;
  }

  @override
  Future<BroadcastResult> sendBroadcast(BroadcastInput input) async {
    broadcasts.add(input);
    await gate?.future;
    if (sendError != null) throw sendError!;
    return BroadcastResult(audienceCount: audience);
  }
}

class _EmptyInbox implements NotificationRepository {
  @override
  Future<NotificationPage> list(
          {required int page, required int limit}) async =>
      const NotificationPage(
          items: <AppNotification>[], unread: 0, total: 0, hasMore: false);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

List<Override> _overrides(FakeAdminNotifications repo) => <Override>[
      notificationAdminRepositoryProvider.overrideWithValue(repo),
      currentUserIdProvider.overrideWithValue('admin-1'),
      branchesProvider.overrideWith((ref) async => const <Branch>[
            Branch(id: 'b1', code: 'CN001', name: 'HVP Quận 1'),
          ]),
      broadcastRanksProvider.overrideWith((ref) async => const <RankInfo>[
            RankInfo(
                id: 'r1',
                order: 1,
                code: 'ROOKIE',
                nameEn: 'ROOKIE',
                dpThreshold: 0,
                minActiveMonths: 0),
          ]),
    ];

/// The screen on top of a home page, so leaving it can be observed.
Future<GoRouter> _pumpPushed(
  WidgetTester tester,
  FakeAdminNotifications repo,
  String location,
) async {
  HvpFonts.useGoogleFonts = false;
  hvpEntranceEnabled = false;
  usePhoneSurface(tester);
  final router = GoRouter(
    routes: <RouteBase>[
      GoRoute(
          path: '/',
          builder: (_, __) => const Scaffold(body: Text('TRANG TRƯỚC'))),
      GoRoute(
          path: AdminPaths.notificationBroadcast,
          builder: (_, __) => const BroadcastScreen()),
      GoRoute(
          path: AdminPaths.notificationTemplates,
          builder: (_, __) => const TemplateListScreen()),
      GoRoute(
          path: AdminPaths.notificationTemplatePattern,
          builder: (_, s) =>
              TemplateEditScreen(eventType: s.pathParameters['event']!)),
    ],
  );
  await tester.pumpWidget(ProviderScope(
    overrides: _overrides(repo),
    child: MaterialApp.router(
      theme: HvpTheme.light(),
      darkTheme: HvpTheme.dark(),
      themeMode: ThemeMode.dark,
      routerConfig: router,
    ),
  ));
  await tester.pumpAndSettle();
  unawaited(router.push<void>(location));
  await tester.pumpAndSettle();
  return router;
}

Finder _field(String label) => find.widgetWithText(TextFormField, label);

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pump();
}

void main() {
  group('admin tab', () {
    testWidgets('opens broadcast and templates above the inbox',
        (tester) async {
      HvpFonts.useGoogleFonts = false;
      hvpEntranceEnabled = false;
      usePhoneSurface(tester);
      final router = GoRouter(
        initialLocation: AdminPaths.notifications,
        routes: <RouteBase>[
          GoRoute(
              path: AdminPaths.notifications,
              builder: (_, __) =>
                  const Scaffold(body: AdminNotificationsTab())),
          GoRoute(
              path: AdminPaths.notificationBroadcast,
              builder: (_, __) => const BroadcastScreen()),
          GoRoute(
              path: AdminPaths.notificationTemplates,
              builder: (_, __) => const TemplateListScreen()),
        ],
      );
      await tester.pumpWidget(ProviderScope(
        overrides: <Override>[
          ..._overrides(FakeAdminNotifications()),
          notificationRepositoryProvider.overrideWithValue(_EmptyInbox()),
        ],
        child:
            MaterialApp.router(theme: HvpTheme.light(), routerConfig: router),
      ));
      await tester.pumpAndSettle();
      expect(find.text('CHƯA CÓ THÔNG BÁO'), findsOneWidget);

      await tester.tap(find.text('GỬI THÔNG BÁO CHUNG'));
      await tester.pumpAndSettle();
      expect(find.byType(BroadcastScreen), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();

      await tester.tap(find.text('MẪU THÔNG BÁO'));
      await tester.pumpAndSettle();
      expect(find.byType(TemplateListScreen), findsOneWidget);
    });

    test('other roles are sent home from the admin notification screens', () {
      for (final role in <AppRole>[
        AppRole.student,
        AppRole.coach,
        AppRole.reception,
      ]) {
        final state = AuthState.signedIn(makeUser(role));
        for (final location in <String>[
          AdminPaths.notificationBroadcast,
          AdminPaths.notificationTemplates,
          AdminPaths.notificationTemplate('RANK_EARNED'),
        ]) {
          expect(redirectFor(state, location), AppPaths.homeOf(role));
        }
      }
    });
  });

  group('template list', () {
    testWidgets('shows name, state and title of each template', (tester) async {
      await pumpHvp(tester, const TemplateListScreen(),
          overrides: _overrides(FakeAdminNotifications()));
      await tester.pumpAndSettle();

      expect(find.text('WORK DONE'), findsWidgets);
      expect(find.text('Ngay sau khi coach xác nhận'), findsOneWidget);
      expect(find.text('ĐANG BẬT'), findsOneWidget);
      expect(find.text('ĐÃ TẮT'), findsOneWidget);
    });

    testWidgets('empty list offers a reload', (tester) async {
      await pumpHvp(tester, const TemplateListScreen(),
          overrides: _overrides(
              FakeAdminNotifications(templates: <NotificationTemplate>[])));
      await tester.pumpAndSettle();

      expect(find.text('CHƯA CÓ MẪU THÔNG BÁO'), findsOneWidget);
      expect(find.text('TẢI LẠI'), findsOneWidget);
    });

    testWidgets('a 403 shows the message and retry loads again',
        (tester) async {
      final repo = FakeAdminNotifications()
        ..loadError = const ApiException(
            code: 'FORBIDDEN', message: 'Bạn không có quyền.', statusCode: 403);
      await pumpHvp(tester, const TemplateListScreen(),
          overrides: _overrides(repo));
      await tester.pumpAndSettle();
      expect(find.text('Bạn không có quyền.'), findsOneWidget);

      repo.loadError = null;
      await tester.tap(find.text('THỬ LẠI'));
      await tester.pumpAndSettle();
      expect(find.text('ĐANG BẬT'), findsOneWidget);
    });
  });

  group('template edit', () {
    final path = AdminPaths.notificationTemplate('SESSION_COMPLETED');

    testWidgets('saves the edited fields and goes back', (tester) async {
      final repo = FakeAdminNotifications();
      await _pumpPushed(tester, repo, path);
      expect(find.text('{dp}'), findsOneWidget);

      await tester.enterText(_field('Tiêu đề *'), 'Xong buổi');
      await _tapVisible(tester, find.text('LƯU'));
      await tester.pumpAndSettle();

      expect(repo.updates.single.$1, 'SESSION_COMPLETED');
      expect(repo.updates.single.$2.title, 'Xong buổi');
      expect(repo.updates.single.$2.isEnabled, isTrue);
      expect(find.text('TRANG TRƯỚC'), findsOneWidget);
      expect(find.text('Đã lưu mẫu thông báo.'), findsOneWidget);
    });

    testWidgets('does not complain while first typing, does on blur',
        (tester) async {
      await _pumpPushed(tester, FakeAdminNotifications(), path);

      await tester.enterText(_field('Tiêu đề *'), 'a');
      await tester.pump();
      expect(find.text('Tiêu đề phải từ 2 đến 120 ký tự.'), findsNothing);

      await tester.tap(_field('Nội dung *'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Tiêu đề phải từ 2 đến 120 ký tự.'), findsOneWidget);

      await tester.enterText(_field('Tiêu đề *'), 'ab');
      await tester.pump();
      expect(find.text('Tiêu đề phải từ 2 đến 120 ký tự.'), findsNothing);
    });

    testWidgets('refuses an unknown variable and keeps what was typed',
        (tester) async {
      final repo = FakeAdminNotifications();
      await _pumpPushed(tester, repo, path);

      await tester.enterText(_field('Nội dung *'), 'Chào {name}');
      await _tapVisible(tester, find.text('LƯU'));
      await tester.pumpAndSettle();

      expect(find.text('Biến {name} không dùng được trong mẫu này.'),
          findsOneWidget);
      expect(find.text('Chào {name}'), findsWidgets);
      expect(repo.updates, isEmpty);
    });

    testWidgets('turning a template off asks first', (tester) async {
      final repo = FakeAdminNotifications();
      await _pumpPushed(tester, repo, path);

      await _tapVisible(tester, find.byType(Switch));
      await _tapVisible(tester, find.text('LƯU'));
      await tester.pumpAndSettle();
      expect(find.text('Tắt thông báo này?'), findsOneWidget);

      await tester.tap(find.text('HỦY').last);
      await tester.pumpAndSettle();
      expect(repo.updates, isEmpty);

      await _tapVisible(tester, find.text('LƯU'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('TẮT'));
      await tester.pumpAndSettle();
      expect(repo.updates.single.$2.isEnabled, isFalse);
    });

    testWidgets('a second tap while saving sends nothing more', (tester) async {
      final repo = FakeAdminNotifications()..gate = Completer<void>();
      await _pumpPushed(tester, repo, path);

      await _tapVisible(tester, find.text('LƯU'));
      await tester.pump();
      expect(find.text('ĐANG XỬ LÝ…'), findsOneWidget);
      await tester.tap(find.text('ĐANG XỬ LÝ…'));
      await tester.pump();
      expect(repo.updates, hasLength(1));

      repo.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('TRANG TRƯỚC'), findsOneWidget);
    });

    testWidgets('a server error stays on the form', (tester) async {
      final repo = FakeAdminNotifications()
        ..saveError = const ApiException(
            code: 'FORBIDDEN', message: 'Bạn không có quyền.', statusCode: 403);
      await _pumpPushed(tester, repo, path);

      await tester.enterText(_field('Tiêu đề *'), 'Mới');
      await _tapVisible(tester, find.text('LƯU'));
      await tester.pumpAndSettle();

      expect(find.text('Bạn không có quyền.'), findsOneWidget);
      expect(find.text('Mới'), findsWidgets);
    });

    testWidgets('leaving with changes asks before dropping them',
        (tester) async {
      await _pumpPushed(tester, FakeAdminNotifications(), path);
      await tester.enterText(_field('Tiêu đề *'), 'Mới');
      await tester.pump();

      await _tapVisible(tester, find.text('HỦY'));
      await tester.pumpAndSettle();
      expect(find.text('Bỏ thay đổi?'), findsOneWidget);
      await tester.tap(find.text('Ở LẠI'));
      await tester.pumpAndSettle();
      expect(find.text('Mới'), findsWidgets);

      await _tapVisible(tester, find.text('HỦY'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('BỎ'));
      await tester.pumpAndSettle();
      expect(find.text('TRANG TRƯỚC'), findsOneWidget);
    });

    testWidgets('an unknown event says it was not found', (tester) async {
      await _pumpPushed(tester, FakeAdminNotifications(),
          AdminPaths.notificationTemplate('NOPE'));
      expect(find.text('KHÔNG TÌM THẤY MẪU'), findsOneWidget);
    });
  });

  group('broadcast', () {
    const path = AdminPaths.notificationBroadcast;

    Future<void> fill(WidgetTester tester) async {
      await tester.enterText(_field('Tiêu đề *'), 'Nghỉ lễ');
      await tester.enterText(_field('Nội dung *'), 'Mai phòng tập nghỉ.');
      await tester.pump();
    }

    Future<void> send(WidgetTester tester) async {
      await _tapVisible(tester, find.text('GỬI THÔNG BÁO'));
      await tester.pumpAndSettle();
    }

    testWidgets('empty form shows both errors and calls nothing',
        (tester) async {
      final repo = FakeAdminNotifications();
      await _pumpPushed(tester, repo, path);
      await send(tester);

      expect(find.text('Nhập tiêu đề.'), findsOneWidget);
      expect(find.text('Nhập nội dung.'), findsOneWidget);
      expect(repo.broadcasts, isEmpty);
    });

    testWidgets('asks first, sends, reports the count and empties the form',
        (tester) async {
      final repo = FakeAdminNotifications();
      await _pumpPushed(tester, repo, path);
      await fill(tester);
      await send(tester);
      expect(
          find.text(
              'Gửi tới tất cả học viên. Thông báo đã gửi không thể thu hồi.'),
          findsOneWidget);

      await tester.tap(find.text('HỦY'));
      await tester.pumpAndSettle();
      expect(repo.broadcasts, isEmpty);
      expect(find.text('Nghỉ lễ'), findsOneWidget);

      await send(tester);
      await tester.tap(find.text('GỬI'));
      await tester.pumpAndSettle();

      expect(repo.broadcasts.single.scope, BroadcastScope.all);
      expect(find.text('Đã gửi tới 7 học viên.'), findsOneWidget);
      expect(find.text('Nghỉ lễ'), findsNothing);
      expect(find.text('Nhập tiêu đề.'), findsNothing);
      expect(find.text('Nhập nội dung.'), findsNothing);
    });

    testWidgets('branch scope needs a branch and sends its id', (tester) async {
      final repo = FakeAdminNotifications();
      await _pumpPushed(tester, repo, path);
      await tester.tap(find.text('Chi nhánh'));
      await tester.pumpAndSettle();
      await fill(tester);
      await send(tester);
      expect(find.text('Chọn chi nhánh.'), findsOneWidget);
      expect(repo.broadcasts, isEmpty);

      await _tapVisible(tester, find.text('Chọn chi nhánh'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('HVP Quận 1'));
      await tester.pumpAndSettle();
      await send(tester);
      await tester.tap(find.text('GỬI'));
      await tester.pumpAndSettle();

      expect(repo.broadcasts.single.scope, BroadcastScope.branch);
      expect(repo.broadcasts.single.branchId, 'b1');
    });

    testWidgets('rank scope needs a rank and sends its id', (tester) async {
      final repo = FakeAdminNotifications()..audience = 0;
      await _pumpPushed(tester, repo, path);
      await tester.tap(find.text('Hạng'));
      await tester.pumpAndSettle();
      await fill(tester);
      await send(tester);
      expect(find.text('Chọn hạng.'), findsOneWidget);

      await _tapVisible(tester, _field('Hạng *'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ROOKIE'));
      await tester.pumpAndSettle();
      await send(tester);
      await tester.tap(find.text('GỬI'));
      await tester.pumpAndSettle();

      expect(repo.broadcasts.single.rankId, 'r1');
      expect(
          find.text('Đã gửi, nhưng không có học viên nào trong phạm vi này.'),
          findsOneWidget);
    });

    testWidgets('a second tap while sending sends once', (tester) async {
      final repo = FakeAdminNotifications()..gate = Completer<void>();
      await _pumpPushed(tester, repo, path);
      await fill(tester);
      await send(tester);
      await tester.tap(find.text('GỬI'));
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.text('ĐANG XỬ LÝ…'));
      await tester.pump();
      expect(repo.broadcasts, hasLength(1));

      repo.gate!.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('a lost connection warns it may have been sent',
        (tester) async {
      final repo = FakeAdminNotifications()
        ..sendError = const ApiException(
            code: ApiErrorCodes.timeout, message: 'Hết thời gian chờ.');
      await _pumpPushed(tester, repo, path);
      await fill(tester);
      await send(tester);
      await tester.tap(find.text('GỬI'));
      await tester.pumpAndSettle();

      expect(find.textContaining('có thể đã được gửi'), findsOneWidget);
      expect(find.text('Nghỉ lễ'), findsOneWidget);
    });

    testWidgets('leaving with typed text asks first', (tester) async {
      await _pumpPushed(tester, FakeAdminNotifications(), path);
      await fill(tester);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Bỏ thay đổi?'), findsOneWidget);
      await tester.tap(find.text('BỎ'));
      await tester.pumpAndSettle();
      expect(find.text('TRANG TRƯỚC'), findsOneWidget);
    });
  });
}
