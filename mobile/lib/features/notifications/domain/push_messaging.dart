/// A push notification as the app sees it. [event] is the server's event type (`SESSION_CANCELLED`, ...).
class PushNote {
  const PushNote({
    required this.event,
    this.title = '',
    this.body = '',
    this.notificationId,
  });

  final String event;
  final String title;
  final String body;

  /// Inbox record created by the API. Present for personal notifications only.
  final String? notificationId;

  /// Event of the push that says a newer app is on the store.
  static const String appUpdate = 'APP_UPDATE';
}

/// The phone's push service.
abstract interface class PushMessaging {
  /// False where push cannot work: the web build, or an app built without the Firebase config file.
  bool get isAvailable;

  /// Whether the phone lets the app show notifications.
  Future<bool> isAllowed();

  /// Asks the phone's permission; true when granted.
  Future<bool> requestPermission();

  Future<String?> token();

  Stream<String> get tokenChanges;

  /// Arrives while the app is open (the phone shows nothing by itself then).
  Stream<PushNote> get received;

  /// The user tapped a notification while the app was in the background.
  Stream<PushNote> get opened;

  /// The notification whose tap started the app, if any.
  Future<PushNote?> launchedBy();
}

class NoPushMessaging implements PushMessaging {
  const NoPushMessaging();

  @override
  bool get isAvailable => false;

  @override
  Future<bool> isAllowed() async => false;

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<String?> token() async => null;

  @override
  Stream<String> get tokenChanges => const Stream<String>.empty();

  @override
  Stream<PushNote> get received => const Stream<PushNote>.empty();

  @override
  Stream<PushNote> get opened => const Stream<PushNote>.empty();

  @override
  Future<PushNote?> launchedBy() async => null;
}
