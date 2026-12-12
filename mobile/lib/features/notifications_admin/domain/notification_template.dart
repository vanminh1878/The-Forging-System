/// An automatic notification of the tenant, as the admin can edit it.
class NotificationTemplate {
  const NotificationTemplate({
    required this.eventType,
    required this.title,
    required this.body,
    required this.isEnabled,
  });

  /// Stable event code, e.g. `SESSION_COMPLETED`.
  final String eventType;
  final String title;
  final String body;

  /// A disabled template makes the server skip the notification.
  final bool isEnabled;
}

/// What the edit form saves.
class TemplateUpdate {
  const TemplateUpdate({
    required this.title,
    required this.body,
    required this.isEnabled,
  });

  final String title;
  final String body;
  final bool isEnabled;
}
