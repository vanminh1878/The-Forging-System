import '../../../core/error/api_exception.dart';
import '../../../core/utils/json_utils.dart';
import '../domain/inactive_account.dart';

/// Reads the `ACCOUNT_INACTIVE` error and its `details`.
InactiveAccount inactiveAccountFrom(ApiException refusal) {
  final details = asMap(refusal.details);
  final fullName = strOrNull(details, 'fullName');
  return InactiveAccount(
    message: refusal.message,
    record: fullName == null
        ? null
        : MemberRecord(
            fullName: fullName,
            memberCode: str(details, 'memberCode'),
            dpBalance: intOf(details, 'dpBalance'),
            marksBalance: intOf(details, 'marksBalance'),
            rankName: strOrNull(details, 'rankName'),
          ),
    frontDesks: <FrontDesk>[
      for (final branch in asList(details['branches']).map(asMap))
        if (strOrNull(branch, 'name') != null)
          FrontDesk(
            name: str(branch, 'name'),
            address: strOrNull(branch, 'address'),
            openingHours: strOrNull(branch, 'openingHours'),
            isHome: boolOf(branch, 'isHome'),
          ),
    ],
  );
}
