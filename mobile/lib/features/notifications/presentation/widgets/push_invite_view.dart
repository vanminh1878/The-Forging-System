import 'package:flutter/material.dart';

import '../../../../core/design/brand_palette.dart';
import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/widgets/brand_widgets.dart';

/// Full page shown after sign-in, before the phone's own permission dialog: why notifications are worth it.
class PushInviteView extends StatelessWidget {
  const PushInviteView(
      {super.key,
      required this.isStaff,
      required this.onAccept,
      required this.onLater});

  final bool isStaff;
  final VoidCallback onAccept;
  final VoidCallback onLater;

  static const List<(IconData, String, String)> _member =
      <(IconData, String, String)>[
    (
      HvpIcons.calendar,
      'Lịch tập thay đổi',
      'Biết ngay khi buổi bị huỷ hoặc đổi giờ'
    ),
    (HvpIcons.trophy, 'Lên hạng và chuỗi tập', 'Ăn mừng từng cột mốc'),
    (HvpIcons.gift, 'Quà đã sẵn sàng', 'Đến quầy nhận phần thưởng'),
  ];

  static const List<(IconData, String, String)> _staff =
      <(IconData, String, String)>[
    (HvpIcons.inbox, 'Yêu cầu mới', 'Biết ngay khi học viên gửi yêu cầu'),
    (HvpIcons.flag, 'Việc cần duyệt', 'Challenge và Rank Trial đang chờ'),
    (HvpIcons.gift, 'Đơn đổi quà', 'Chuẩn bị và giao quà kịp lúc'),
  ];

  @override
  Widget build(BuildContext context) {
    final p = BrandPalette.of(context);
    final t = context.txt;
    return Material(
      color: p.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(
              height: 6,
              child: DecoratedBox(
                  decoration: BoxDecoration(gradient: BrandPalette.gradient))),
          Expanded(
            child: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Center(
                        child:
                            BrandHalo(tile: 104, badge: HvpIcons.bellRinging)),
                    const SizedBox(height: 16),
                    Text(
                      isStaff
                          ? 'ĐỪNG LỠ\nVIỆC CẦN LÀM'
                          : 'ĐỪNG LỠ\nBUỔI TẬP NÀO',
                      textAlign: TextAlign.center,
                      style: t.titleL
                          .copyWith(fontSize: 32, height: 1.15, color: p.ink),
                    ),
                    const SizedBox(height: 18),
                    for (final (icon, title, detail)
                        in isStaff ? _staff : _member)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          border: Border.all(color: p.outline),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: <Widget>[
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                  color: p.tint,
                                  borderRadius: BorderRadius.circular(12)),
                              child: Icon(icon, size: 22, color: p.onTint),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(title,
                                      style: t.bodyL.copyWith(color: p.ink)),
                                  Text(detail,
                                      style: t.bodySmall
                                          .copyWith(color: p.inkSoft)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  BrandButton(label: 'Bật thông báo', onPressed: onAccept),
                  TextButton(
                    onPressed: onLater,
                    child: Text('Để sau',
                        style: t.body.copyWith(color: p.inkSoft)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
