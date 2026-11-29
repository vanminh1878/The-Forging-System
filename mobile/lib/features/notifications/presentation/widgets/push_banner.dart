import 'package:flutter/material.dart';

import '../../../../core/design/brand_palette.dart';
import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/design/hvp_layout.dart';
import '../../../../core/widgets/brand_widgets.dart';
import '../../domain/push_messaging.dart';

/// Card sliding down over the app for a push that arrives while it is open. It counts down for
/// [lifetime] and closes itself; swiping it up closes it too.
class PushBanner extends StatefulWidget {
  const PushBanner(
      {super.key,
      required this.note,
      required this.onOpen,
      required this.onClose});

  final PushNote note;
  final VoidCallback onOpen;
  final VoidCallback onClose;

  static const Duration lifetime = Duration(seconds: 5);

  @override
  State<PushBanner> createState() => _PushBannerState();
}

class _PushBannerState extends State<PushBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _life =
      AnimationController(vsync: this, duration: PushBanner.lifetime);

  @override
  void initState() {
    super.initState();
    _life.addStatusListener((status) {
      if (status == AnimationStatus.completed) widget.onClose();
    });
    _life.forward();
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  /// The small round mark telling what kind of news this is.
  (IconData, Color, Color) get _badge {
    final event = widget.note.event;
    if (event == 'SESSION_CANCELLED') {
      return (HvpIcons.close, BrandPalette.alert, BrandPalette.onAlert);
    }
    if (event.startsWith('RANK')) {
      return (HvpIcons.trophy, BrandPalette.yellow, BrandPalette.logoInk);
    }
    if (event.startsWith('ARMORY')) {
      return (HvpIcons.gift, BrandPalette.logoInk, BrandPalette.yellow);
    }
    return (HvpIcons.bellFill, BrandPalette.yellow, BrandPalette.logoInk);
  }

  @override
  Widget build(BuildContext context) {
    final p = BrandPalette.of(context);
    final t = context.txt;
    final (icon, fill, mark) = _badge;
    return Align(
      alignment: Alignment.topCenter,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Dismissible(
            key: ObjectKey(widget.note),
            direction: DismissDirection.up,
            onDismissed: (_) => widget.onClose(),
            child: Semantics(
              liveRegion: true,
              container: true,
              child: Material(
                color: p.surface,
                elevation: 8,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side:
                      const BorderSide(color: BrandPalette.yellow, width: 1.5),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: <Widget>[
                          Stack(
                            clipBehavior: Clip.none,
                            children: <Widget>[
                              const BrandTile(size: 50),
                              Positioned(
                                right: -8,
                                bottom: -8,
                                child: Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: fill,
                                    border:
                                        Border.all(color: p.surface, width: 2),
                                  ),
                                  child: Icon(icon, size: 12, color: mark),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 18),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(widget.note.title,
                                    style: t.titleS.copyWith(color: p.ink),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis),
                                Text(widget.note.body,
                                    style:
                                        t.bodySmall.copyWith(color: p.inkSoft),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: BrandPalette.yellow,
                              foregroundColor: BrandPalette.logoInk,
                              minimumSize: const Size(
                                  HvpLayout.minTap + 4, HvpLayout.minTap),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            onPressed: widget.onOpen,
                            child: const Text('XEM'),
                          ),
                        ],
                      ),
                    ),
                    // The time left before the card closes by itself.
                    AnimatedBuilder(
                      animation: _life,
                      builder: (_, __) => FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: 1 - _life.value,
                        child: const ColoredBox(
                            color: BrandPalette.yellow,
                            child: SizedBox(height: 4)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
