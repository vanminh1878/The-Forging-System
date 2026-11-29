import 'package:flutter/material.dart';

import '../../../core/design/brand_palette.dart';
import '../../../core/design/hvp_context.dart';
import '../../../core/design/hvp_icons.dart';
import '../../../core/widgets/brand_widgets.dart';

/// A newer build exists: a sheet over the app that can be put off.
class UpdateOptionalView extends StatelessWidget {
  const UpdateOptionalView(
      {super.key, required this.onUpdate, required this.onLater});

  final VoidCallback onUpdate;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    final p = BrandPalette.of(context);
    final t = context.txt;
    return Stack(
      children: <Widget>[
        ModalBarrier(
            color: context.hvp.shadow.withAlpha(170), dismissible: false),
        Align(
          alignment: Alignment.bottomCenter,
          child: Material(
            color: p.surface,
            clipBehavior: Clip.antiAlias,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Center(child: BrandHalo(tile: 132)),
                    const SizedBox(height: 12),
                    Text('NÂNG CẤP ĐÃ SẴN SÀNG',
                        textAlign: TextAlign.center,
                        style: t.titleL.copyWith(fontSize: 28, color: p.ink)),
                    const SizedBox(height: 8),
                    Text(
                        'Cập nhật để dùng tính năng mới nhất. Chỉ mất chưa đầy một phút.',
                        textAlign: TextAlign.center,
                        style: t.bodySmall.copyWith(color: p.inkSoft)),
                    const SizedBox(height: 12),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (final label in const <String>[
                          'Tính năng mới',
                          'Sửa lỗi',
                          'Mượt hơn'
                        ])
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                                color: p.tint,
                                borderRadius: BorderRadius.circular(20)),
                            child: Text(label,
                                style: t.caption.copyWith(color: p.onTint)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    BrandButton(label: 'Cập nhật ngay', onPressed: onUpdate),
                    TextButton(
                        onPressed: onLater,
                        child: Text('Để sau',
                            style: t.body.copyWith(color: p.inkSoft))),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The installed build is no longer supported: covers the whole app.
class UpdateRequiredView extends StatelessWidget {
  const UpdateRequiredView({super.key, required this.onUpdate});

  final VoidCallback onUpdate;

  @override
  Widget build(BuildContext context) {
    final p = BrandPalette.of(context);
    final t = context.txt;
    return Material(
      color: p.surface,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const BrandHalo(
                            tile: 150, badge: HvpIcons.arrowUp, glow: true),
                        const SizedBox(height: 20),
                        Text('LÊN ĐÀI VỚI\nBẢN MỚI NHẤT',
                            textAlign: TextAlign.center,
                            style: t.titleL.copyWith(
                                fontSize: 32, height: 1.15, color: p.ink)),
                        const SizedBox(height: 12),
                        Text(
                            'Bản đang dùng không còn được hỗ trợ. Cập nhật để tiếp tục tập luyện cùng HVP.',
                            textAlign: TextAlign.center,
                            style: t.body.copyWith(color: p.inkSoft)),
                      ],
                    ),
                  ),
                ),
              ),
              BrandButton(label: 'Cập nhật ngay', onPressed: onUpdate),
            ],
          ),
        ),
      ),
    );
  }
}
