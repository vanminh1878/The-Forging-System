import 'package:flutter/material.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/widgets/hvp_button.dart';

/// Yes / no question before an action that affects many learners or drops what
/// was typed. Resolves to true only when [confirmLabel] is pressed.
Future<bool> confirmAdminAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Hủy',
  bool danger = false,
}) async {
  final accepted = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title, style: dialogContext.txt.titleM),
      content: Text(message, style: dialogContext.txt.body),
      actions: <Widget>[
        HvpButton.ghost(
          label: cancelLabel,
          small: true,
          onPressed: () => Navigator.of(dialogContext).pop(false),
        ),
        HvpButton(
          label: confirmLabel,
          small: true,
          variant: danger ? HvpButtonVariant.danger : HvpButtonVariant.primary,
          onPressed: () => Navigator.of(dialogContext).pop(true),
        ),
      ],
    ),
  );
  return accepted ?? false;
}

/// Asked when leaving a form with unsaved input.
Future<bool> confirmDiscard(BuildContext context) => confirmAdminAction(
      context,
      title: 'Bỏ thay đổi?',
      message: 'Nội dung bạn vừa nhập sẽ không được lưu.',
      confirmLabel: 'Bỏ',
      cancelLabel: 'Ở lại',
      danger: true,
    );
