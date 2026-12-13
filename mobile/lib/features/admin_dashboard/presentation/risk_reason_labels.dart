import 'package:flutter/material.dart';

import '../../../core/design/hvp_context.dart';

class RiskReasonLabels extends StatelessWidget {
  const RiskReasonLabels({super.key, required this.reasons});
  final List<String> reasons;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 6,
        runSpacing: 6,
        children: <Widget>[
          for (final reason in reasons)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              color: context.hvp.surfaceHigh,
              child: Text(reason,
                  style: context.txt.caption.copyWith(color: context.hvp.red)),
            ),
        ],
      );
}
