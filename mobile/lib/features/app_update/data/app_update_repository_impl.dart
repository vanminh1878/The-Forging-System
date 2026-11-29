import '../../../core/network/api_client.dart';
import '../../../core/utils/json_utils.dart';
import '../domain/app_release.dart';

class AppUpdateRepositoryImpl implements AppUpdateRepository {
  AppUpdateRepositoryImpl(this._api);

  final ApiClient _api;

  @override
  Future<AppRelease> release(String platform) async {
    final data = (await _api.get('/app/version',
            query: <String, dynamic>{'platform': platform}, auth: false))
        .dataMap;
    return AppRelease(
      latestBuild: intOf(data, 'latestBuild'),
      minBuild: intOf(data, 'minBuild'),
      storeUrl: str(data, 'storeUrl'),
    );
  }
}
