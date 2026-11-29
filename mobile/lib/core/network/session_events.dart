import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../error/api_exception.dart';

/// Bumped when the refresh token is rejected; the auth controller listens to it
/// and signs the user out. This indirection keeps networking free of any
/// dependency on the auth feature.
class SessionExpiredNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void expire() => state = state + 1;
}

final sessionExpiredProvider =
    NotifierProvider<SessionExpiredNotifier, int>(SessionExpiredNotifier.new);

/// The last refusal of a session because the learner is INACTIVE; the auth
/// controller listens to it and shows the matching screen.
class AccountInactiveNotifier extends Notifier<ApiException?> {
  @override
  ApiException? build() => null;

  void report(ApiException refusal) => state = refusal;
}

final accountInactiveProvider =
    NotifierProvider<AccountInactiveNotifier, ApiException?>(
        AccountInactiveNotifier.new);
