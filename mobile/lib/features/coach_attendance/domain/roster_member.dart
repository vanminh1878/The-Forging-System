/// Learners of one session (`GET /coach/sessions/:id/roster`). Pure Dart.
library;

import '../../schedule/domain/schedule_models.dart' show SessionStatus;
import 'academy.dart' show AcademyResult;

class RosterMember {
  const RosterMember({
    required this.memberId,
    required this.memberCode,
    required this.fullName,
    required this.status,
    this.avatarUrl,
    this.rankName,
    this.otherBranch = false,
    this.checkinAt,
    this.completionPercent,
    this.dpAwarded = 0,
    this.coachNote,
    this.academyResult,
  });

  final String memberId;
  final String memberCode;
  final String fullName;
  final String? avatarUrl;
  final String? rankName;

  /// The learner's home branch is not the branch of this session.
  final bool otherBranch;

  /// `upcoming` means no check-in yet.
  final SessionStatus status;
  final DateTime? checkinAt;
  final int? completionPercent;
  final int dpAwarded;
  final String? coachNote;

  /// The recorded Academy / exam result, null while there is none.
  final AcademyResult? academyResult;

  bool get hasCheckedIn => checkinAt != null;

  bool get isReviewed =>
      status == SessionStatus.confirmedPass ||
      status == SessionStatus.confirmedFail ||
      status == SessionStatus.absent;

  /// A passed session is final; everyone else can still be (re)reviewed.
  bool get canReview => status != SessionStatus.confirmedPass;
}

enum RosterFilter {
  all('Tất cả'),
  pending('Chưa đánh giá'),
  reviewed('Đã đánh giá');

  const RosterFilter(this.label);

  final String label;

  bool matches(RosterMember m) => switch (this) {
        RosterFilter.all => true,
        RosterFilter.pending => !m.isReviewed,
        RosterFilter.reviewed => m.isReviewed,
      };

  List<RosterMember> apply(List<RosterMember> members) =>
      members.where(matches).toList(growable: false);
}
