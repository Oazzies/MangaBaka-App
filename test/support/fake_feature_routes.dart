import 'activity_fixtures.dart';
import 'fake_bulk_summary.dart';
import 'profile_block_fixtures.dart';
import 'profile_catalog_fixtures.dart';
import 'profile_fixtures.dart';
import 'upcoming_fixtures.dart';
import 'work_fixtures.dart';

(int, Object?)? fakeFeatureRoute(Uri uri) {
  final path = uri.path;
  // No banner or links: image loading needs plugins the test host lacks.
  if (path == '/v2/my/profile') return (200, myProfileResponse(links: []));
  if (path == '/v2/my/profile/blocks') {
    final response = ProfileBlockFixtures.myBlocksResponse();
    (response['data'] as Map)['catalog'] = ProfileCatalogFixtures.catalog();
    return (200, response);
  }
  if (RegExp(r'^/v2/users/[^/]+/profile$').hasMatch(path)) {
    final response = publicProfileResponse(links: []);
    final data = response['data'] as Map;
    data['blocks'] = ProfileBlockFixtures.all();
    (data['user'] as Map)['avatar_url'] = null;
    return (200, response);
  }
  if (path == '/v2/badges') return (200, badgeCatalogResponse());
  if (UpcomingFixtures.respond(uri) case final upcoming?) return upcoming;
  if (WorkFixtures.respond(path) case final work?) return work;
  if (path.endsWith('/my/library/bulk/summary')) return fakeBulkSummary(uri);
  if (RegExp(r'^/v1/my/library/\d+$').hasMatch(path)) {
    return (200, ActivityFixtures.entry());
  }
  if (path.endsWith('/activity') && uri.queryParameters['series_id'] != null) {
    return (200, ActivityFixtures.history(uri.queryParameters['cursor']));
  }
  if (path.endsWith('/activity')) {
    return (200, ActivityFixtures.page(uri.queryParameters['cursor']));
  }
  return null;
}
