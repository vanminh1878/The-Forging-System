import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/app_update/domain/app_release.dart';
import '../features/app_update/presentation/app_update_providers.dart';
import '../features/app_update/presentation/update_views.dart';
import '../features/auth/domain/auth_user.dart';
import '../features/auth/presentation/providers/auth_controller.dart';
import '../features/auth/presentation/providers/auth_providers.dart';
import '../features/notifications/domain/push_messaging.dart';
import '../features/notifications/presentation/notification_providers.dart';
import '../features/notifications/presentation/notification_target.dart';
import '../features/notifications/presentation/push_providers.dart';
import '../features/notifications/presentation/widgets/push_banner.dart';
import '../features/notifications/presentation/widgets/push_invite_view.dart';
import 'route_paths.dart';
import 'router.dart';

/// Where tapping a push leads: a learner goes to its subject; staff goes to its actionable queue.
NotificationTarget pushDestination(String event, AppRole role) =>
    switch (role) {
      AppRole.student => notificationTarget(event) ??
          const NotificationTarget(StudentPaths.notifications),
      AppRole.coach => coachNotificationTarget(event) ??
          const NotificationTarget(CoachPaths.notifications),
      AppRole.reception => receptionNotificationTarget(event) ??
          const NotificationTarget(ReceptionPaths.notifications),
      AppRole.admin =>
        const NotificationTarget(AdminPaths.notifications, isTab: true),
    };

/// What floats above every screen: the push banner, the invitation to switch notifications on and the
/// app update prompts. It also acts on tapped notifications.
class AppOverlays extends ConsumerStatefulWidget {
  const AppOverlays({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppOverlays> createState() => _AppOverlaysState();
}

class _AppOverlaysState extends ConsumerState<AppOverlays>
    with WidgetsBindingObserver {
  final List<StreamSubscription<PushNote>> _subscriptions =
      <StreamSubscription<PushNote>>[];
  PushNote? _banner;

  /// A tapped notification waiting for the session to be restored.
  PushNote? _waiting;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final messaging = ref.read(pushMessagingProvider);
    _subscriptions
      ..add(messaging.received.listen(_received))
      ..add(messaging.opened.listen(_open));
    unawaited(messaging.launchedBy().then((note) {
      if (note != null && mounted) _open(note);
    }).catchError((Object _) {}));
    ref.listenManual<AuthState>(authControllerProvider, (_, next) {
      final waiting = _waiting;
      if (next.isSignedIn && waiting != null) {
        _waiting = null;
        // After the router has left the splash screen for the role's home.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _open(waiting);
        });
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final s in _subscriptions) {
      unawaited(s.cancel());
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // Back from the store or the phone settings: both answers may have changed.
    ref.invalidate(appReleaseProvider);
    final user = ref.read(currentUserProvider);
    if (user != null) {
      unawaited(ref
          .read(pushRegistrarProvider)
          .onSignedIn(user)
          .catchError((Object _) {}));
    }
  }

  void _received(PushNote note) {
    if (note.event == PushNote.appUpdate) {
      ref.invalidate(appReleaseProvider);
    } else if (ref.read(currentUserProvider) != null) {
      ref.invalidate(notificationsProvider);
      unawaited(ref.read(unreadCountProvider.notifier).refresh());
    }
    setState(() => _banner = note);
  }

  void _open(PushNote note) {
    setState(() => _banner = null);
    if (note.event == PushNote.appUpdate) {
      // Asked for again on purpose, so an earlier "later" no longer counts.
      unawaited(ref.read(dismissedUpdateProvider.notifier).dismiss(0));
      ref.invalidate(appReleaseProvider);
      return;
    }
    final user = ref.read(currentUserProvider);
    if (user == null) {
      _waiting = note;
      return;
    }
    final notificationId = note.notificationId;
    if (user.appRole == AppRole.student && notificationId != null) {
      unawaited(
          ref.read(notificationsProvider.notifier).markRead(notificationId));
    }
    final target = pushDestination(note.event, user.appRole);
    final router = ref.read(routerProvider);
    if (target.isTab) {
      router.go(target.path);
    } else {
      unawaited(router.push<void>(target.path));
    }
  }

  @override
  Widget build(BuildContext context) {
    final update = ref.watch(updatePromptProvider);
    final invite = ref.watch(pushInviteProvider).valueOrNull ?? false;
    final user = ref.watch(currentUserProvider);
    final banner = _banner;

    final Widget? cover;
    if (update != null && update.need == UpdateNeed.required) {
      cover = UpdateRequiredView(
          onUpdate: () => ref.read(openStoreProvider)(update.release.storeUrl));
    } else if (update != null) {
      cover = UpdateOptionalView(
        onUpdate: () => ref.read(openStoreProvider)(update.release.storeUrl),
        onLater: () => ref
            .read(dismissedUpdateProvider.notifier)
            .dismiss(update.release.latestBuild),
      );
    } else if (invite && user != null) {
      cover = PushInviteView(
        isStaff: user.appRole != AppRole.student,
        onAccept: () => answerPushInvite(ref, accept: true),
        onLater: () => answerPushInvite(ref, accept: false),
      );
    } else {
      cover = null;
    }

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        widget.child,
        if (banner != null)
          PushBanner(
            key: ObjectKey(banner),
            note: banner,
            onOpen: () => _open(banner),
            onClose: () {
              if (mounted && identical(_banner, banner)) {
                setState(() => _banner = null);
              }
            },
          ),
        if (cover != null) cover,
      ],
    );
  }
}
