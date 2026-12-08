import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/utils/latest_request.dart';
import 'package:mangabaka_app/features/profile/models/mb_profile.dart';
import 'package:mangabaka_app/features/profile/models/profile_badge.dart';
import 'package:mangabaka_app/features/profile/models/profile_details.dart';
import 'package:mangabaka_app/features/profile/services/profile_api.dart';

/// The signed-in user's header. A failed refresh keeps what is shown: the header is decoration,
/// never a reason to show an error over the profile.
class ProfileHeaderController extends ChangeNotifier {
  /// [profile] seeds what the last visit showed, so the first frame already has its final height.
  ProfileHeaderController({required ProfileApi api, MbProfile? profile})
    : _api = api {
    if (profile != null) _seed(profile);
  }

  final ProfileApi _api;
  final LatestRequest _detailsRequest = LatestRequest();
  final LatestRequest _badgesRequest = LatestRequest();
  bool _disposed = false;

  ProfileDetails? _details;
  List<ProfileBadge> _badges = const [];

  ProfileDetails? get details => _details;
  List<ProfileBadge> get badges => _badges;

  Future<void> load(MbProfile profile) {
    if (_details == null) _seed(profile);
    return Future.wait([_loadDetails(), refreshBadges(profile)]);
  }

  void _seed(MbProfile profile) {
    _details = _api.cachedMine(profile.id);
    if (_badges.isEmpty) {
      _badges = _api.cachedBadges(profile.badges) ?? const [];
    }
  }

  /// The earned badges ride on [MbProfile], so a refreshed profile may carry new ones.
  Future<void> refreshBadges(MbProfile profile) async {
    final ticket = _badgesRequest.begin();
    try {
      final badges = await _api.resolveBadges(profile.badges);
      if (!_applies(_badgesRequest, ticket)) return;
      _badges = badges;
      notifyListeners();
    } catch (e, st) {
      LoggingService.logger.warning('Profile badges failed to load', e, st);
    }
  }

  /// What the editor just saved, shown without asking the server again.
  void show(ProfileDetails details) {
    _detailsRequest.invalidate();
    _details = details;
    notifyListeners();
  }

  /// On sign-out, so the next account never sees this one's header.
  void clear() {
    _detailsRequest.invalidate();
    _badgesRequest.invalidate();
    _details = null;
    _badges = const [];
    notifyListeners();
  }

  Future<void> _loadDetails() async {
    final ticket = _detailsRequest.begin();
    try {
      final details = await _api.fetchMine();
      if (!_applies(_detailsRequest, ticket)) return;
      _details = details;
      notifyListeners();
    } catch (e, st) {
      LoggingService.logger.warning('Profile header failed to load', e, st);
    }
  }

  bool _applies(LatestRequest request, int ticket) =>
      !_disposed && request.isCurrent(ticket);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
