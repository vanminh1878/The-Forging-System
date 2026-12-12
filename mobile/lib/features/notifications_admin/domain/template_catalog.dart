import 'notification_admin_rules.dart';
import 'notification_template.dart';

/// What the server does not send with a template: its display name, when it is
/// sent and which `{variables}` it may use (with a sample value for the preview).
class TemplateInfo {
  const TemplateInfo({
    required this.name,
    required this.timing,
    required this.variables,
  });

  final String name;
  final String timing;

  /// Variable name (without braces) to sample value.
  final Map<String, String> variables;
}

/// Mirror of `DEFAULT_TEMPLATES` and of the variables each call site passes to
/// `notifyFromTemplate` in the backend. Keep both in step when an event is added.
abstract final class TemplateCatalog {
  static const Map<String, TemplateInfo> byEvent = <String, TemplateInfo>{
    'SESSION_COMPLETED': TemplateInfo(
      name: 'WORK DONE',
      timing: 'Ngay sau khi coach xác nhận',
      variables: <String, String>{'dp': '100'},
    ),
    'NEAR_RANK': TemplateInfo(
      name: 'Sắp lên hạng',
      timing: 'Khi còn ít hơn hoặc bằng 120 DP tới hạng kế',
      variables: <String, String>{'remain': '80', 'nextRank': 'THE FORGED'},
    ),
    'RANK_EARNED': TemplateInfo(
      name: 'RANK EARNED',
      timing: 'Ngay khi hệ thống mở hạng mới',
      variables: <String, String>{'rank': 'THE FORGED'},
    ),
    'STREAK_WARNING': TemplateInfo(
      name: 'Đừng để chuỗi dừng lại',
      timing: 'Thứ Bảy nếu chưa đủ buổi tuần',
      variables: <String, String>{
        'done': '2',
        'target': '3',
        'missing': '1',
        'streak': '5',
      },
    ),
    'STREAK_LOST': TemplateInfo(
      name: 'THE STREAK ENDS',
      timing: 'Sau khi chốt tuần không đạt và hết Freeze',
      variables: <String, String>{'streak': '5'},
    ),
    'INACTIVE_7D': TemplateInfo(
      name: "YOU'VE BEEN GONE FOR 7 DAYS",
      timing: 'Sau 7 ngày không check-in',
      variables: <String, String>{},
    ),
    'ARMORY_READY': TemplateInfo(
      name: 'YOUR MARKS ARE WAITING',
      timing: 'Khi đơn đổi quà sẵn sàng nhận',
      variables: <String, String>{'branch': 'HVP Quận 1'},
    ),
    'MEMBERSHIP_EXPIRE': TemplateInfo(
      name: 'EARNED. NOT GIVEN.',
      timing: 'Trước khi gói tập hết hạn',
      variables: <String, String>{
        'rank': 'THE FORGED',
        'days': '7',
        'sessions': '3',
      },
    ),
    'COMEBACK_BONUS': TemplateInfo(
      name: 'WELCOME BACK',
      timing: 'Khi quay lại sau từ 14 ngày vắng',
      variables: <String, String>{'days': '14', 'dp': '50'},
    ),
    'LEADERBOARD_TOP': TemplateInfo(
      name: 'Top bảng xếp hạng',
      timing: 'Khi chốt mùa bảng xếp hạng DP cuối năm',
      variables: <String, String>{
        'year': '2026',
        'position': '1',
        'dp': '2400',
        'prize': 'Găng tay HVP',
      },
    ),
  };

  /// Display info of [template]. An event this build does not know yet is shown
  /// by its code and may keep the variables it already contains.
  static TemplateInfo of(NotificationTemplate template) {
    final known = byEvent[template.eventType];
    if (known != null) return known;
    final used = NotificationAdminRules.variablesIn(
        '${template.title} ${template.body}');
    return TemplateInfo(
      name: template.eventType,
      timing: '',
      variables: <String, String>{for (final v in used) v: v},
    );
  }

  /// Catalog order (the order of the product document); unknown events last.
  static List<NotificationTemplate> sorted(List<NotificationTemplate> items) {
    final order = byEvent.keys.toList(growable: false);
    int rank(NotificationTemplate t) {
      final i = order.indexOf(t.eventType);
      return i < 0 ? order.length : i;
    }

    return List<NotificationTemplate>.of(items)
      ..sort((a, b) {
        final byRank = rank(a).compareTo(rank(b));
        return byRank != 0 ? byRank : a.eventType.compareTo(b.eventType);
      });
  }
}
