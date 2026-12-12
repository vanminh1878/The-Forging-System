/// Who receives a broadcast.
enum BroadcastScope { all, branch, rank }

/// What the broadcast form sends. [branchId] / [rankId] only matter for the
/// matching [scope].
class BroadcastInput {
  const BroadcastInput({
    required this.scope,
    required this.title,
    required this.body,
    this.branchId,
    this.rankId,
  });

  final BroadcastScope scope;
  final String title;
  final String body;
  final String? branchId;
  final String? rankId;
}

class BroadcastResult {
  const BroadcastResult({required this.audienceCount});

  /// Learners in scope at the time of sending.
  final int audienceCount;
}
