import 'package:flutter/material.dart';

import '../../../core/design/hvp_context.dart';

/// The complement of renewal rate is an observed cohort metric, not a churn prediction.
enum RenewalSeverity { normal, warning, critical }

RenewalSeverity renewalSeverity(int renewedRate) {
  final notRenewed = 100 - renewedRate.clamp(0, 100);
  if (notRenewed >= 40) return RenewalSeverity.critical;
  if (notRenewed >= 20) return RenewalSeverity.warning;
  return RenewalSeverity.normal;
}

Color renewalSeverityColor(BuildContext context, RenewalSeverity severity) =>
    switch (severity) {
      RenewalSeverity.normal => context.hvp.emerald,
      RenewalSeverity.warning => context.hvp.amber,
      RenewalSeverity.critical => context.hvp.red,
    };
