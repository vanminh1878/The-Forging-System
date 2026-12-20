import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/features/admin_dashboard/presentation/renewal_severity.dart';

void main() {
  test('renewal severity classifies the non-renewed share at the boundaries',
      () {
    expect(renewalSeverity(81), RenewalSeverity.normal);
    expect(renewalSeverity(80), RenewalSeverity.warning);
    expect(renewalSeverity(61), RenewalSeverity.warning);
    expect(renewalSeverity(60), RenewalSeverity.critical);
    expect(renewalSeverity(0), RenewalSeverity.critical);
    expect(renewalSeverity(100), RenewalSeverity.normal);
  });
}
