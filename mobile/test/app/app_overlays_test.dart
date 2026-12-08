import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/app/app_overlays.dart';
import 'package:hvp_forging/app/route_paths.dart';
import 'package:hvp_forging/core/config/app_config.dart';
import 'package:hvp_forging/core/network/api_client.dart';
import 'package:hvp_forging/core/network/dio_factory.dart';
import 'package:hvp_forging/core/storage/storage_providers.dart';
import 'package:hvp_forging/core/storage/token_store.dart';
import 'package:hvp_forging/features/app_update/data/app_update_repository_impl.dart';
import 'package:hvp_forging/features/app_update/domain/app_release.dart';
import 'package:hvp_forging/features/app_update/presentation/app_update_providers.dart';
import 'package:hvp_forging/features/auth/domain/auth_user.dart';
import 'package:hvp_forging/features/auth/domain/push_registrar.dart';
import 'package:hvp_forging/features/auth/presentation/providers/auth_controller.dart';
import 'package:hvp_forging/features/auth/presentation/providers/auth_providers.dart';
import 'package:hvp_forging/features/notifications/data/device_push_registrar.dart';
import 'package:hvp_forging/features/notifications/domain/push_messaging.dart';
import 'package:hvp_forging/features/notifications/presentation/push_providers.dart';
import 'package:hvp_forging/features/notifications/presentation/widgets/push_banner.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/scripted_adapter.dart';
import '../helpers/test_harness.dart';

class FakeMessaging implements PushMessaging {
  FakeMessaging({this.allowed = false, this.grant = true});

  bool allowed;
  final bool grant;
  int permissionRequests = 0;
  final StreamController<String> tokens = StreamController<String>.broadcast();
  final StreamController<PushNote> incoming =
      StreamController<PushNote>.broadcast();
  final StreamController<PushNote> taps =
      StreamController<PushNote>.broadcast();

  @override
  bool get isAvailable => true;

  @override
  Future<bool> isAllowed() async => allowed;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return allowed = grant;
  }

  @override
  Future<String?> token() async => 'token-1';

  @override
  Stream<String> get tokenChanges => tokens.stream;

  @override
  Stream<PushNote> get received => incoming.stream;

  @override
  Stream<PushNote> get opened => taps.stream;

  @override
  Future<PushNote?> launchedBy() async => null;
}

class FakeRegistry implements DeviceTokenRegistry {
  final List<String> calls = <String>[];

  @override
  Future<void> register(
          {required String token,
          required DevicePlatform platform,
          String? provider}) async =>
      calls.add('register $token ${platform.wire} $provider');

  @override
  Future<void> unregister(String token) async => calls.add('unregister $token');
}

class _Auth extends AuthController {
  _Auth(this.user);

  final AuthUser? user;

  @override
  AuthState build() =>
      user == null ? const AuthState.signedOut() : AuthState.signedIn(user!);
}

class _Releases implements AppUpdateRepository {
  _Releases(this.value);

  AppRelease value;

  @override
  Future<AppRelease> release(String platform) async => value;
}

const _student = AuthUser(
    id: 'u1',
    fullName: 'Hoc Vien',
    appRole: AppRole.student,
    roles: <String>['MEMBER']);

const _release = AppRelease(
    latestBuild: 20, minBuild: 10, storeUrl: 'https://store.example/app');

void main() {
  late List<String> opened;
  late SharedPreferences prefs;

  Future<void> pump(
    WidgetTester tester, {
    FakeMessaging? messaging,
    AuthUser? user = _student,
    int? build,
    AppRelease release = _release,
    Map<String, Object> stored = const <String, Object>{},
  }) async {
    SharedPreferences.setMockInitialValues(stored);
    prefs = await SharedPreferences.getInstance();
    opened = <String>[];
    await pumpHvp(tester,
        const AppOverlays(child: Scaffold(body: Center(child: Text('APP')))),
        overrides: <Override>[
          sharedPreferencesProvider.overrideWithValue(prefs),
          authControllerProvider.overrideWith(() => _Auth(user)),
          pushMessagingProvider
              .overrideWithValue(messaging ?? const NoPushMessaging()),
          pushRegistrarProvider.overrideWithValue(const NoopPushRegistrar()),
          installedBuildProvider.overrideWithValue(build),
          storePlatformProvider.overrideWithValue('ANDROID'),
          appUpdateRepositoryProvider.overrideWithValue(_Releases(release)),
          openStoreProvider.overrideWithValue((url) async => opened.add(url)),
        ]);
    await tester.pumpAndSettle();
  }

  test(
      'update rule: required below the minimum, optional below the latest, never without a store page',
      () {
    expect(updateNeed(9, _release), UpdateNeed.required);
    expect(updateNeed(10, _release), UpdateNeed.optional);
    expect(updateNeed(19, _release), UpdateNeed.optional);
    expect(updateNeed(20, _release), UpdateNeed.none);
    expect(updateNeed(21, _release), UpdateNeed.none);
    expect(
        updateNeed(
            1, const AppRelease(latestBuild: 20, minBuild: 10, storeUrl: '')),
        UpdateNeed.none);
    expect(
        updateNeed(
            1,
            const AppRelease(
                latestBuild: 0, minBuild: 0, storeUrl: 'https://x')),
        UpdateNeed.none);
  });

  test(
      'version repository asks GET /app/version for the platform without a token',
      () async {
    final dio = createApiDio(
      config: const AppConfig(
          apiBaseUrl: 'http://test.local/api/v1', tenantCode: 'hvp'),
      tokens: MemoryTokenStore(
          const StoredTokens(accessToken: 'secret', refreshToken: 'refresh')),
    );
    final adapter = ScriptedAdapter((_) => okEnvelope(<String, dynamic>{
          'latestBuild': 20,
          'minBuild': 10,
          'storeUrl': 'https://store.example/app'
        }));
    dio.httpClientAdapter = adapter;

    final release =
        await AppUpdateRepositoryImpl(ApiClient(dio)).release('ANDROID');

    final request = adapter.requests.single;
    expect(request.path, '/app/version');
    expect(request.queryParameters, <String, dynamic>{'platform': 'ANDROID'});
    expect(request.headers.containsKey('Authorization'), isFalse);
    expect((release.latestBuild, release.minBuild, release.storeUrl),
        (20, 10, 'https://store.example/app'));
  });

  test(
      'registrar sends the token as a Firebase one, follows changes and removes it on sign-out',
      () async {
    final messaging = FakeMessaging();
    final registry = FakeRegistry();
    final registrar =
        DevicePushRegistrar(messaging, registry, DevicePlatform.ios);

    await registrar.onSignedIn(_student);
    messaging.tokens.add('token-2');
    await pumpEventQueue();
    await registrar.onSigningOut();

    expect(registry.calls, <String>[
      'register token-1 IOS FCM',
      'register token-2 IOS FCM',
      'unregister token-2'
    ]);
  });

  test('registrar does nothing where push is not available', () async {
    final registry = FakeRegistry();
    final registrar = DevicePushRegistrar(
        const NoPushMessaging(), registry, DevicePlatform.web);

    await registrar.onSignedIn(_student);
    await registrar.onSigningOut();

    expect(registry.calls, isEmpty);
  });

  test(
      'a tapped push leads the learner to its subject and staff to its working queue',
      () {
    expect(pushDestination('RANK_EARNED', AppRole.student).path,
        StudentPaths.fighterRecord);
    expect(pushDestination('BROADCAST', AppRole.student).path,
        StudentPaths.notifications);
    expect((
      pushDestination('ARMORY_ORDER', AppRole.reception).path,
      pushDestination('ARMORY_ORDER', AppRole.reception).isTab
    ), (
      ReceptionPaths.handover,
      true
    ));
    expect((
      pushDestination('CHALLENGE_EVIDENCE', AppRole.coach).path,
      pushDestination('CHALLENGE_EVIDENCE', AppRole.coach).isTab
    ), (
      CoachPaths.challenge,
      true
    ));
    final admin = pushDestination('RANK_TRIAL_ADMIN', AppRole.admin);
    expect((admin.path, admin.isTab), (AdminPaths.notifications, true));
  });

  testWidgets('without push or a known build the app is left alone',
      (tester) async {
    await pump(tester);

    expect(find.text('APP'), findsOneWidget);
    expect(find.text('BẬT THÔNG BÁO'), findsNothing);
    expect(find.text('CẬP NHẬT NGAY'), findsNothing);
  });

  testWidgets('invite: accepting asks the phone once and is not shown again',
      (tester) async {
    final messaging = FakeMessaging();
    await pump(tester, messaging: messaging);
    expect(find.textContaining('BUỔI TẬP NÀO'), findsOneWidget);

    await tester.tap(find.text('BẬT THÔNG BÁO'));
    await tester.pumpAndSettle();

    expect(messaging.permissionRequests, 1);
    expect(find.text('BẬT THÔNG BÁO'), findsNothing);
    expect(prefs.getBool('push_prompt_seen:u1'), isTrue);
  });

  testWidgets('invite: "later" closes it without asking the phone',
      (tester) async {
    final messaging = FakeMessaging();
    await pump(tester, messaging: messaging);

    await tester.tap(find.text('Để sau'));
    await tester.pumpAndSettle();

    expect(messaging.permissionRequests, 0);
    expect(find.text('BẬT THÔNG BÁO'), findsNothing);
  });

  for (final (name, messaging, user, stored)
      in <(String, FakeMessaging, AuthUser?, Map<String, Object>)>[
    (
      'already allowed',
      FakeMessaging(allowed: true),
      _student,
      <String, Object>{}
    ),
    (
      'already answered',
      FakeMessaging(),
      _student,
      <String, Object>{'push_prompt_seen:u1': true}
    ),
    ('signed out', FakeMessaging(), null, <String, Object>{}),
    (
      'the password must be changed first',
      FakeMessaging(),
      const AuthUser(
          id: 'u2',
          fullName: 'Coach',
          appRole: AppRole.coach,
          mustChangePassword: true),
      <String, Object>{},
    ),
  ]) {
    testWidgets('invite: not shown when $name', (tester) async {
      await pump(tester, messaging: messaging, user: user, stored: stored);

      expect(find.text('BẬT THÔNG BÁO'), findsNothing);
    });
  }

  testWidgets('a push while open slides in a card that closes itself',
      (tester) async {
    final messaging = FakeMessaging(allowed: true);
    await pump(tester, messaging: messaging, user: null);

    messaging.incoming.add(const PushNote(
        event: 'SESSION_CANCELLED', title: 'BUỔI TẬP BỊ HUỶ', body: 'Lớp tối'));
    await tester.pump();
    await tester.pump();
    expect(find.text('BUỔI TẬP BỊ HUỶ'), findsOneWidget);
    expect(find.text('XEM'), findsOneWidget);

    await tester.pump(PushBanner.lifetime);
    await tester.pumpAndSettle();
    expect(find.text('BUỔI TẬP BỊ HUỶ'), findsNothing);
  });

  testWidgets('a required update covers the app and opens the store',
      (tester) async {
    await pump(tester, build: 9);

    expect(find.textContaining('BẢN MỚI NHẤT'), findsOneWidget);
    expect(find.text('Để sau'), findsNothing);
    await tester.tap(find.text('CẬP NHẬT NGAY'));
    await tester.pump();

    expect(opened, <String>['https://store.example/app']);
    expect(find.textContaining('BẢN MỚI NHẤT'), findsOneWidget);
  });

  testWidgets('an optional update can be put off until a newer build appears',
      (tester) async {
    await pump(tester, build: 15);
    expect(find.text('NÂNG CẤP ĐÃ SẴN SÀNG'), findsOneWidget);

    await tester.tap(find.text('Để sau'));
    await tester.pumpAndSettle();

    expect(find.text('NÂNG CẤP ĐÃ SẴN SÀNG'), findsNothing);
    expect(prefs.getInt('app_update_dismissed_build'), 20);
  });

  testWidgets('a build already put off is not asked again, a newer one is',
      (tester) async {
    await pump(tester,
        build: 15, stored: <String, Object>{'app_update_dismissed_build': 20});
    expect(find.text('NÂNG CẤP ĐÃ SẴN SÀNG'), findsNothing);

    await pump(tester,
        build: 15,
        release: const AppRelease(
            latestBuild: 21,
            minBuild: 0,
            storeUrl: 'https://store.example/app'),
        stored: <String, Object>{'app_update_dismissed_build': 20});
    expect(find.text('NÂNG CẤP ĐÃ SẴN SÀNG'), findsOneWidget);
  });

  testWidgets('tapping the update notification asks again even after "later"',
      (tester) async {
    final messaging = FakeMessaging(allowed: true);
    await pump(tester,
        messaging: messaging,
        build: 15,
        stored: <String, Object>{'app_update_dismissed_build': 20});

    messaging.taps.add(const PushNote(event: PushNote.appUpdate));
    await tester.pumpAndSettle();

    expect(find.text('NÂNG CẤP ĐÃ SẴN SÀNG'), findsOneWidget);
  });
}
