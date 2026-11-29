import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../design/hvp_context.dart';
import '../design/hvp_layout.dart';
import '../utils/haptics.dart';
import '../utils/time_input.dart';
import 'hvp_bottom_sheet.dart';
import 'hvp_button.dart';

/// 24-hour time picker made of two wheels that are scrolled up and down. Returns null when cancelled.
Future<TimeOfDay?> showHvpTimeWheel(BuildContext context,
        {required TimeOfDay initial, String title = 'Chọn giờ'}) =>
    showHvpSheet<TimeOfDay>(context,
        title: title, builder: (_) => HvpTimeWheel(initial: initial));

class HvpTimeWheel extends StatefulWidget {
  const HvpTimeWheel({super.key, required this.initial});

  final TimeOfDay initial;

  /// Height of one number on a wheel.
  static const double itemExtent = HvpLayout.minTap;

  @override
  State<HvpTimeWheel> createState() => _HvpTimeWheelState();
}

class _HvpTimeWheelState extends State<HvpTimeWheel> {
  late int _hour = widget.initial.hour;
  late int _minute = widget.initial.minute;

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    final value = TimeOfDay(hour: _hour, minute: _minute);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(formatHm(value),
              key: const ValueKey<String>('time-wheel-value'),
              textAlign: TextAlign.center,
              style: t.titleL.copyWith(fontSize: 38, color: c.gold)),
          const SizedBox(height: 8),
          SizedBox(
            height: HvpTimeWheel.itemExtent * 5,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                // The band marking the chosen row.
                IgnorePointer(
                  child: Container(
                    height: HvpTimeWheel.itemExtent,
                    margin: const EdgeInsets.symmetric(horizontal: 24),
                    decoration: BoxDecoration(
                      color: c.goldSoft,
                      border: Border.symmetric(
                          horizontal: BorderSide(color: c.gold, width: 2)),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    _Wheel(
                        key: const ValueKey<String>('hour-wheel'),
                        label: 'Giờ',
                        count: 24,
                        initial: _hour,
                        onChanged: (v) => setState(() => _hour = v)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(':', style: t.titleL.copyWith(fontSize: 30)),
                    ),
                    _Wheel(
                        key: const ValueKey<String>('minute-wheel'),
                        label: 'Phút',
                        count: 60,
                        initial: _minute,
                        onChanged: (v) => setState(() => _minute = v)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: HvpButton.secondary(
                    label: 'Huỷ',
                    expand: true,
                    onPressed: () => Navigator.of(context).pop()),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: HvpButton.primary(
                    label: 'Chọn',
                    expand: true,
                    onPressed: () => Navigator.of(context).pop(value)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One looping column of numbers; the one in the middle is the value. Tapping a number scrolls to it.
class _Wheel extends StatefulWidget {
  const _Wheel(
      {super.key,
      required this.label,
      required this.count,
      required this.initial,
      required this.onChanged});

  final String label;
  final int count;
  final int initial;
  final ValueChanged<int> onChanged;

  @override
  State<_Wheel> createState() => _WheelState();
}

class _WheelState extends State<_Wheel> {
  late final FixedExtentScrollController _controller =
      FixedExtentScrollController(initialItem: widget.initial);
  late int _selected = widget.initial;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// A looping wheel counts items without end in both directions.
  int _wrap(int index) => index % widget.count;

  void _changed(int index) {
    final value = _wrap(index);
    Haptics.light();
    setState(() => _selected = value);
    widget.onChanged(value);
  }

  void _scrollTo(int index) => _controller.animateToItem(index,
      duration: const Duration(milliseconds: 220), curve: Curves.easeOut);

  @override
  Widget build(BuildContext context) {
    final c = context.hvp;
    final t = context.txt;
    return SizedBox(
      width: 96,
      child: Semantics(
        label: widget.label,
        value: _selected.toString().padLeft(2, '0'),
        child: ScrollConfiguration(
          // The web build has no touch screen: dragging with the mouse must scroll the wheel too.
          behavior: ScrollConfiguration.of(context).copyWith(
              scrollbars: false, dragDevices: PointerDeviceKind.values.toSet()),
          child: ListWheelScrollView.useDelegate(
            controller: _controller,
            itemExtent: HvpTimeWheel.itemExtent,
            physics: const FixedExtentScrollPhysics(),
            diameterRatio: 2.2,
            onSelectedItemChanged: _changed,
            childDelegate: ListWheelChildBuilderDelegate(
              builder: (context, index) {
                final value = _wrap(index);
                final selected = value == _selected;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _scrollTo(index),
                  child: Center(
                    child: Text(
                      value.toString().padLeft(2, '0'),
                      style: t.titleL.copyWith(
                          fontSize: selected ? 30 : 22,
                          color: selected ? c.textPrimary : c.textMuted),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
