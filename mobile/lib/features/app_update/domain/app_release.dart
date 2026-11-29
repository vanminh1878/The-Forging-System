/// What the server says about the app on this platform's store (`GET /app/version`).
class AppRelease {
  const AppRelease(
      {required this.latestBuild,
      required this.minBuild,
      required this.storeUrl});

  /// Newest build on the store; 0 = nothing announced.
  final int latestBuild;

  /// Builds below this one must update before use; 0 = none.
  final int minBuild;
  final String storeUrl;
}

enum UpdateNeed { none, optional, required }

/// Whether the installed [build] should update. Without a store page nothing is asked: a required update
/// nobody can perform would lock the app.
UpdateNeed updateNeed(int build, AppRelease release) {
  if (release.storeUrl.isEmpty) return UpdateNeed.none;
  if (build < release.minBuild) return UpdateNeed.required;
  if (build < release.latestBuild) return UpdateNeed.optional;
  return UpdateNeed.none;
}

abstract interface class AppUpdateRepository {
  /// [platform] is `ANDROID` or `IOS`.
  Future<AppRelease> release(String platform);
}
