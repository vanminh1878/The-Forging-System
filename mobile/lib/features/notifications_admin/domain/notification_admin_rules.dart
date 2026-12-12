/// Client side mirror of the zod schemas of the admin notification routes.
/// Lengths are UTF-16 code units on both sides (JS `length`, Dart `length`),
/// so an emoji counts as two.
abstract final class NotificationAdminRules {
  static const int textMin = 2;
  static const int titleMax = 120;
  static const int bodyMax = 1000;

  static final RegExp _variable = RegExp(r'\{(\w+)\}');

  static String? title(String? value) =>
      _length(value, 'Tiêu đề', max: titleMax);

  static String? body(String? value) =>
      _length(value, 'Nội dung', max: bodyMax);

  static String? _length(String? value, String field, {required int max}) {
    final length = (value ?? '').trim().length;
    if (length == 0) return 'Nhập ${field.toLowerCase()}.';
    if (length < textMin || length > max) {
      return '$field phải từ $textMin đến $max ký tự.';
    }
    return null;
  }

  /// Variable names used in [text], in order of first appearance.
  static List<String> variablesIn(String text) => <String>{
        for (final m in _variable.allMatches(text)) m.group(1)!,
      }.toList(growable: false);

  /// The server prints a variable it has no value for as-is, so refuse those
  /// that are not in [allowed].
  static String? variables(String text, Iterable<String> allowed) {
    final known = allowed.toSet();
    final unknown = <String>[
      for (final v in variablesIn(text))
        if (!known.contains(v)) '{$v}',
    ];
    if (unknown.isEmpty) return null;
    return 'Biến ${unknown.join(', ')} không dùng được trong mẫu này.';
  }

  /// Fills [text] with the sample values of the preview.
  static String preview(String text, Map<String, String> samples) => text
      .replaceAllMapped(_variable, (m) => samples[m.group(1)] ?? m.group(0)!);
}
