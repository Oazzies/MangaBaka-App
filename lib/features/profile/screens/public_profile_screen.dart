import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_screen_header.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/screens/profile/desktop_public_profile_page.dart';
import 'package:mangabaka_app/features/activity/screens/activity_screen.dart';
import 'package:mangabaka_app/features/profile/controllers/public_profile_controller.dart';
import 'package:mangabaka_app/features/profile/models/profile_details.dart';
import 'package:mangabaka_app/features/profile/services/profile_api.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_blocks_view.dart';
import 'package:mangabaka_app/features/profile/widgets/public/public_profile_body.dart';
import 'package:mangabaka_app/features/stacks/screens/stacks_list_screen.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';

/// Someone's profile page as the website shows it, or yours as visitors see it.
class PublicProfileScreen extends StatefulWidget {
  /// Null: your own page, with the blocks visitors do not see yet.
  final String? username;

  const PublicProfileScreen({super.key, required String this.username});

  const PublicProfileScreen.mine({super.key}) : username = null;

  /// Your own name, in any case, opens [openMine]: yours as visitors see it, plus what they do not.
  static Future<void> open(BuildContext context, String username) {
    final name = username.trim();
    final mine = getIt<ProfileAuthService>().cachedProfile?.preferredUsername;
    if (mine != null && mine.toLowerCase() == name.toLowerCase()) {
      return openMine(context);
    }
    return Navigator.of(
      context,
    ).push(AppTransitions.slideRight(PublicProfileScreen(username: name)));
  }

  static Future<void> openMine(BuildContext context) => Navigator.of(
    context,
  ).push(AppTransitions.slideRight(const PublicProfileScreen.mine()));

  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen> {
  late final ProfileAuthService _auth = getIt<ProfileAuthService>();
  late final PublicProfileController _controller = switch (widget.username) {
    final name? => PublicProfileController.user(getIt<ProfileApi>(), name),
    null => PublicProfileController.mine(
      getIt<ProfileApi>(),
      user: () => _sessionUser,
    ),
  };

  bool get _own => widget.username == null;

  ProfileUser get _sessionUser => switch (_auth.cachedProfile) {
    final profile? => ProfileUser.fromSession(profile),
    null => const ProfileUser(username: ''),
  };

  ProfileUser get _placeholder => switch (widget.username) {
    final name? => ProfileUser(username: name),
    null => _sessionUser,
  };

  @override
  void initState() {
    super.initState();
    _controller.load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Yours opens your whole feed; someone else's, the public part of theirs.
  void _openActivity() {
    final name = _controller.view?.user.username ?? widget.username;
    if (_own || name == null) {
      ActivityScreen.open(context);
    } else {
      ActivityScreen.open(context, username: name);
    }
  }

  void _openStacks(ProfileUser user) => StacksListScreen.open(
    context,
    StacksListSource.user(user.username, user.shownName),
  );

  @override
  Widget build(BuildContext context) {
    if (DesktopLayout.isActive(context)) {
      return DesktopPublicProfilePage(
        controller: _controller,
        placeholder: _placeholder,
        own: _own,
        onOpenActivity: _openActivity,
        onOpenStacks: _openStacks,
      );
    }
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: mbScreenAppBar(title: LocalizationService().translate('profile')),
      body: SafeArea(
        top: false,
        bottom: false,
        child: PublicProfileBody(
          controller: _controller,
          placeholder: _placeholder,
          options: ProfileBlockOptions(
            own: _own,
            onOpenActivity: _openActivity,
          ),
          onOpenStacks: _openStacks,
        ),
      ),
    );
  }
}
