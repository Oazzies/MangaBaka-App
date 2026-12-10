import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/exceptions/server_api_exception.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/utils/latest_request.dart';
import 'package:mangabaka_app/features/profile/models/my_profile_blocks.dart';
import 'package:mangabaka_app/features/profile/models/profile_block.dart';
import 'package:mangabaka_app/features/profile/models/profile_details.dart';
import 'package:mangabaka_app/features/profile/services/profile_api.dart';

/// A profile page as a visitor sees it: header and blocks.
class PublicProfileView {
  final ProfileUser user;
  final ProfileDetails details;
  final ProfileLayoutMode layoutMode;
  final List<ProfileBlock> blocks;

  /// Your own page, where blocks visitors do not see yet show why.
  final bool own;

  const PublicProfileView({
    required this.user,
    required this.details,
    required this.layoutMode,
    required this.blocks,
    this.own = false,
  });
}

typedef PublicProfileLoader = Future<PublicProfileView> Function();

class PublicProfileController extends ChangeNotifier {
  PublicProfileController({required PublicProfileLoader load}) : _load = load;

  /// Someone's page, `GET /v2/users/{username}/profile`.
  factory PublicProfileController.user(ProfileApi api, String username) =>
      PublicProfileController(
        load: () async {
          final profile = await api.fetchPublic(username);
          return PublicProfileView(
            user: profile.user,
            details: profile.details,
            layoutMode: profile.layoutMode,
            blocks: ProfileBlock.listFrom(profile.blocks),
          );
        },
      );

  /// Your page: your header with the session's name and avatar, and your blocks.
  factory PublicProfileController.mine(
    ProfileApi api, {
    required ProfileUser Function() user,
  }) => PublicProfileController(
    load: () async {
      final (details, mine) = await _both(api.fetchMine(), api.fetchMyBlocks());
      return PublicProfileView(
        user: user(),
        details: details,
        layoutMode: mine.layoutMode,
        blocks: mine.blocks,
        own: true,
      );
    },
  );

  final PublicProfileLoader _load;
  final LatestRequest _request = LatestRequest();
  bool _disposed = false;

  PublicProfileView? _view;
  bool _loading = false;
  Object? _error;

  /// Kept through a reload, so a refresh never blanks the page.
  PublicProfileView? get view => _view;
  bool get loading => _loading;
  Object? get error => _error;

  /// No such user: retrying cannot help.
  bool get notFound => switch (_error) {
    final ServerApiException e => e.isNotFound,
    _ => false,
  };

  Future<void> load() async {
    final ticket = _request.begin();
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final view = await _load();
      if (_disposed || !_request.isCurrent(ticket)) return;
      _view = view;
    } catch (e, st) {
      if (_disposed || !_request.isCurrent(ticket)) return;
      LoggingService.logger.warning('Profile page failed to load', e, st);
      _error = e;
    }
    _loading = false;
    notifyListeners();
  }

  static Future<(ProfileDetails, MyProfileBlocks)> _both(
    Future<ProfileDetails> details,
    Future<MyProfileBlocks> blocks,
  ) async {
    try {
      return await (details, blocks).wait;
    } on ParallelWaitError<
      (ProfileDetails?, MyProfileBlocks?),
      (AsyncError?, AsyncError?)
    > catch (e) {
      final first = (e.errors.$1 ?? e.errors.$2)!;
      Error.throwWithStackTrace(first.error, first.stackTrace);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
