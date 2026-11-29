import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/app/hvp_app.dart';
import 'package:hvp_forging/app/role_redirect.dart';
import 'package:hvp_forging/app/route_paths.dart';
import 'package:hvp_forging/core/config/app_config.dart';
import 'package:hvp_forging/core/design/hvp_text_styles.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/core/network/api_client.dart';
import 'package:hvp_forging/core/network/dio_factory.dart';
import 'package:hvp_forging/core/network/token_refresher.dart';
import 'package:hvp_forging/core/storage/storage_providers.dart';
import 'package:hvp_forging/core/storage/token_store.dart';
import 'package:hvp_forging/core/widgets/entrance.dart';
import 'package:hvp_forging/features/auth/data/auth_repository_impl.dart';
import 'package:hvp_forging/features/auth/data/inactive_account_dto.dart';
import 'package:hvp_forging/features/auth/domain/inactive_account.dart';
import 'package:hvp_forging/features/auth/presentation/providers/auth_controller.dart';
import 'package:hvp_forging/features/auth/presentation/providers/auth_providers.dart';
import 'package:hvp_forging/features/auth/presentation/screens/account_inactive_screen.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/scripted_adapter.dart';
import '../../helpers/test_harness.dart';

const AppConfig _config =
    AppConfig(apiBaseUrl: 'http://test.local/api/v1', tenantCode: 'hvp');

const String _message =
    'Tài khoản không hoạt động. Toàn bộ DP, hạng và HVP Marks vẫn được lưu - liên hệ lễ tân để kích hoạt lại gói tập.';

const Map<String, dynamic> _details = <String, dynamic>{
  'fullName': 'Phạm Quay Lại',
  'memberCode': 'HVP000042',
  'dpBalance': 1640,
  'marksBalance': 85,
  'rankName': 'THE FORGED',
  'branches': <Map<String, dynamic>>[
    <String, dynamic>{
      'name': 'HVP Boxing - Riverside',
      'address': '25 Nguyễn Hữu Thọ, Quận 7',
      'openingHours': '06:00 - 22:00',
      'isHome': true,
    },
    <String, dynamic>{
      'name': 'HVP Boxing - The Corner',
      'address': null,
      'openingHours': null,
      'isHome': false,
    },
  ],
};

const ApiException _refusal = ApiException(
  code: 'ACCOUNT_INACTIVE',
  message: _message,
  statusCode: 403,
  details: _details,
);

ResponseBody _refuse() =>
    errorEnvelope(403, 'ACCOUNT_INACTIVE', _message, details: _details);

/// A Dio wired like the app's one, recording every inactive refusal.
({
  Dio dio,
  MemoryTokenStore tokens,
  List<ApiException> refusals,
  List<int> expired
}) _client(ResponseBody Function(RequestOptions) handler) {
  final tokens = MemoryTokenStore(
      const StoredTokens(accessToken: 'access', refreshToken: 'refresh'));
  final refusals = <ApiException>[];
  final expired = <int>[];
  final dio = createApiDio(
    config: _config,
    tokens: tokens,
    refresher: _RefusedRefresher(),
    onSessionExpired: () => expired.add(1),
    onAccountInactive: refusals.add,
  );
  dio.httpClientAdapter = ScriptedAdapter(handler);
  return (dio: dio, tokens: tokens, refusals: refusals, expired: expired);
}

class _RefusedRefresher implements TokenRefresher {
  @override
  Future<StoredTokens> refresh(String refreshToken) async => throw _refusal;
}

Future<ProviderContainer> _pumpApp(
    WidgetTester tester, FakeAuthRepository repo) async {
  HvpFonts.useGoogleFonts = false;
  hvpEntranceEnabled = false;
  usePhoneSurface(tester);
  final container = ProviderContainer(overrides: <Override>[
    authRepositoryProvider.overrideWithValue(repo),
    tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
  ]);
  addTearDown(container.dispose);
  await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const HvpApp()));
  await tester.pumpAndSettle();
  return container;
}

void main() {
  group('reading the refusal', () {
    test('keeps the record and the front desks', () {
      final account = inactiveAccountFrom(_refusal);

      expect(account.message, _message);
      expect(account.record!.fullName, 'Phạm Quay Lại');
      expect(account.record!.dpBalance, 1640);
      expect(account.record!.marksBalance, 85);
      expect(account.frontDesks.map((d) => d.name),
          <String>['HVP Boxing - Riverside', 'HVP Boxing - The Corner']);
      expect(account.frontDesks.first.isHome, isTrue);
      expect(account.frontDesks.last.address, isNull);
    });

    test('survives a refusal without details', () {
      final account = inactiveAccountFrom(const ApiException(
          code: 'ACCOUNT_INACTIVE', message: _message, statusCode: 403));

      expect(account.record, isNull);
      expect(account.frontDesks, isEmpty);
    });
  });

  group('networking', () {
    test('a refused request drops the session and reports it', () async {
      final t = _client((o) => _refuse());

      await expectLater(
          ApiClient(t.dio).get('/me/membership'), throwsA(isA<ApiException>()));

      expect(await t.tokens.read(), isNull);
      expect(t.refusals.single.code, 'ACCOUNT_INACTIVE');
      expect(t.expired, isEmpty);
    });

    test('a refused refresh reports inactive, not an expired session',
        () async {
      final t = _client((o) => errorEnvelope(401, 'UNAUTHORIZED', 'Hết phiên'));

      await expectLater(
          ApiClient(t.dio).get('/me/membership'), throwsA(anything));

      expect(await t.tokens.read(), isNull);
      expect(t.refusals, hasLength(1));
      expect(t.expired, isEmpty);
    });

    test('sign-in is left to the form handler', () async {
      final t = _client((o) => _refuse());
      final repo = AuthRepositoryImpl(ApiClient(t.dio), t.tokens);

      await expectLater(repo.login(identifier: '0912345678', password: 'x'),
          throwsA(isA<ApiException>()));

      expect(t.refusals, isEmpty);
    });

    test('restoring an inactive session throws and clears it', () async {
      final t = _client((o) => _refuse());
      final repo = AuthRepositoryImpl(ApiClient(t.dio), t.tokens);

      await expectLater(
        repo.restoreSession(),
        throwsA(isA<ApiException>()
            .having((e) => e.code, 'code', 'ACCOUNT_INACTIVE')),
      );
      expect(await t.tokens.read(), isNull);
    });
  });

  group('routing', () {
    final blocked =
        AuthState.signedOut(inactive: inactiveAccountFrom(_refusal));

    test('an inactive account only sees its screen', () {
      for (final location in <String>[
        AppPaths.splash,
        AppPaths.login,
        AppPaths.register,
        StudentPaths.home,
      ]) {
        expect(redirectFor(blocked, location), AppPaths.accountInactive);
      }
      expect(redirectFor(blocked, AppPaths.accountInactive), isNull);
    });

    test('the screen is closed to everyone else', () {
      expect(redirectFor(const AuthState.signedOut(), AppPaths.accountInactive),
          AppPaths.login);
    });

    testWidgets('signing in opens the screen and the button leads back',
        (tester) async {
      final repo = FakeAuthRepository(loginError: _refusal);
      final container = await _pumpApp(tester, repo);

      await container
          .read(authControllerProvider.notifier)
          .login(identifier: '0912345678', password: 'x');
      await tester.pumpAndSettle();

      expect(find.byType(AccountInactiveScreen), findsOneWidget);
      expect(find.text(_message), findsOneWidget);

      await tester.ensureVisible(find.text('QUAY LẠI ĐĂNG NHẬP'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('QUAY LẠI ĐĂNG NHẬP'));
      await tester.pumpAndSettle();

      expect(find.byType(AccountInactiveScreen), findsNothing);
      expect(container.read(authControllerProvider).inactive, isNull);
    });
  });

  group('screen', () {
    Future<void> pump(WidgetTester tester, InactiveAccount account,
        {ThemeMode mode = ThemeMode.dark}) async {
      await pumpHvp(
        tester,
        const AccountInactiveScreen(),
        themeMode: mode,
        overrides: <Override>[
          authControllerProvider.overrideWith(() => _Blocked(account)),
        ],
      );
      await tester.pumpAndSettle();
    }

    for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
      testWidgets('shows the record and the front desks (${mode.name})',
          (tester) async {
        await pump(tester, inactiveAccountFrom(_refusal), mode: mode);

        expect(find.text('Phạm Quay Lại'), findsOneWidget);
        expect(find.text('1.640'), findsOneWidget);
        expect(find.text('85'), findsOneWidget);
        expect(find.text('THE FORGED'), findsOneWidget);
        expect(find.text('HVP Boxing - Riverside'), findsOneWidget);
        expect(find.text('CHI NHÁNH CỦA BẠN'), findsOneWidget);
        expect(find.text('Giờ mở cửa: 06:00 - 22:00'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('still points to the front desk without details',
        (tester) async {
      await pump(tester, const InactiveAccount(message: _message));

      expect(
          find.textContaining('chi nhánh HVP Boxing gần nhất'), findsOneWidget);
      expect(find.text('HVP Marks'), findsNothing);
    });

    testWidgets('long names do not overflow', (tester) async {
      final long = 'Chi nhánh có tên rất dài ' * 8;
      await pump(
        tester,
        InactiveAccount(
          message: _message,
          record: MemberRecord(
              fullName: long,
              memberCode: 'HVP1',
              dpBalance: 123456789,
              marksBalance: 987654321,
              rankName: long),
          frontDesks: <FrontDesk>[
            FrontDesk(name: long, address: long, openingHours: long),
          ],
        ),
      );

      expect(tester.takeException(), isNull);
    });
  });
}

class _Blocked extends AuthController {
  _Blocked(this.account);

  final InactiveAccount account;

  @override
  AuthState build() => AuthState.signedOut(inactive: account);
}
