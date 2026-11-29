import 'package:flutter/material.dart';

import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/widgets/hvp_button.dart';
import '../../../../core/widgets/icon_label.dart';

/// Above the roster: enter or leave the multi selection, and pick everyone who
/// still waits.
class SelectionToolbar extends StatelessWidget {
  const SelectionToolbar({
    super.key,
    required this.selecting,
    required this.allPendingSelected,
    required this.onStart,
    required this.onDone,
    required this.onToggleAll,
    this.blockedReason,
  });

  final bool selecting;
  final bool allPendingSelected;

  /// Null when nobody can be picked.
  final VoidCallback? onStart;
  final VoidCallback onDone;
  final VoidCallback onToggleAll;

  /// Why the session cannot be reviewed now.
  final String? blockedReason;

  @override
  Widget build(BuildContext context) {
    final reason = blockedReason;
    if (reason != null) {
      return IconLabel(
          icon: HvpIcons.clock, label: reason, iconColor: context.hvp.amber);
    }
    if (!selecting) {
      return Row(
        children: <Widget>[
          Expanded(
              child: Text('Chạm vào học viên để đánh giá từng người.',
                  style: context.txt.caption)),
          const SizedBox(width: 8),
          HvpButton.secondary(
            label: 'Chọn nhiều',
            icon: HvpIcons.boxOn,
            small: true,
            onPressed: onStart,
          ),
        ],
      );
    }
    return Row(
      children: <Widget>[
        Expanded(
          child: HvpButton.ghost(
            label: allPendingSelected ? 'Bỏ chọn hết' : 'Chọn chưa đánh giá',
            icon: allPendingSelected ? HvpIcons.boxOff : HvpIcons.checks,
            small: true,
            onPressed: onToggleAll,
          ),
        ),
        const SizedBox(width: 8),
        HvpButton.secondary(
          label: 'Xong',
          icon: HvpIcons.close,
          small: true,
          onPressed: onDone,
        ),
      ],
    );
  }
}

/// Fixed under the roster while selecting.
class SelectionActionBar extends StatelessWidget {
  const SelectionActionBar(
      {super.key, required this.count, required this.onReview});

  final int count;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: HvpButton.gold(
            label: 'Đánh giá $count học viên',
            icon: HvpIcons.checks,
            expand: true,
            onPressed: count == 0 ? null : onReview,
          ),
        ),
      );
}
