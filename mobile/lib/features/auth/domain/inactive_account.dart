/// What the server tells a learner whose account turned INACTIVE
/// (`403 ACCOUNT_INACTIVE`, AUTH-10).
class InactiveAccount {
  const InactiveAccount({
    required this.message,
    this.record,
    this.frontDesks = const <FrontDesk>[],
  });

  final String message;

  /// The learner's kept data; null when the server did not send it.
  final MemberRecord? record;

  /// Where to ask for reactivation, the learner's home branch first.
  final List<FrontDesk> frontDesks;
}

class MemberRecord {
  const MemberRecord({
    required this.fullName,
    required this.memberCode,
    required this.dpBalance,
    required this.marksBalance,
    this.rankName,
  });

  final String fullName;
  final String memberCode;
  final int dpBalance;
  final int marksBalance;
  final String? rankName;
}

class FrontDesk {
  const FrontDesk({
    required this.name,
    this.address,
    this.openingHours,
    this.isHome = false,
  });

  final String name;
  final String? address;
  final String? openingHours;
  final bool isHome;
}
