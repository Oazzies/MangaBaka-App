import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/shell/desktop_shell.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_carousel.dart';
import 'package:mangabaka_app/desktop/screens/profile/desktop_profile_actions.dart';
import 'package:mangabaka_app/desktop/screens/profile/desktop_profile_statistics.dart';
import 'package:mangabaka_app/desktop/screens/profile/desktop_reading_overview.dart';
import 'package:mangabaka_app/desktop/screens/profile/desktop_recent_activity.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_cover_card.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_sign_in_prompt.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/browse/utils/browse_navigation.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/library/services/mappers/db_to_api_mapper.dart';
import 'package:mangabaka_app/features/profile/controllers/profile_header_controller.dart';
import 'package:mangabaka_app/features/profile/mixins/profile_data_mixin.dart';
import 'package:mangabaka_app/features/profile/models/profile_details.dart';
import 'package:mangabaka_app/features/profile/screens/my_stacks_owner.dart';
import 'package:mangabaka_app/features/profile/screens/reading_history_owner.dart';
import 'package:mangabaka_app/features/profile/screens/year_in_review_owner.dart';
import 'package:mangabaka_app/features/profile/screens/year_in_review_screen.dart';
import 'package:mangabaka_app/features/profile/services/profile_api.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/profile/services/snapshot_service.dart';
import 'package:mangabaka_app/features/profile/services/statistics_service.dart';
import 'package:mangabaka_app/features/profile/services/year_in_review_service.dart';
import 'package:mangabaka_app/features/profile/widgets/dialogs/logout_dialog.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_header.dart';
import 'package:mangabaka_app/features/publisher/utils/open_publisher.dart';
import 'package:mangabaka_app/features/series/services/metadata_service.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';

part 'desktop_profile_sections_part.dart';
part 'desktop_profile_cards_part.dart';

class DesktopProfileScreen extends StatefulWidget {
  static final GlobalKey<DesktopProfileScreenState> stateKey =
      GlobalKey<DesktopProfileScreenState>();

  const DesktopProfileScreen({super.key});

  @override
  State<DesktopProfileScreen> createState() => DesktopProfileScreenState();
}

class DesktopProfileScreenState extends State<DesktopProfileScreen>
    with
        ProfileDataMixin,
        RecentActivityOwner,
        ReadingHistoryOwner,
        YearInReviewOwner,
        MyStacksOwner
    implements DesktopRefreshable {
  static final _logger = LoggingService.logger;

  late final ProfileAuthService _auth;
  late final LibraryService _library;
  late final StatisticsService _stats;
  late final SnapshotService _snapshots;
  late final ProfileHeaderController _header;

  bool _wasSyncing = false;
  bool _signedIn = false;

  @override
  bool get includeStatisticHighlights => true;

  @override
  ProfileAuthService get auth => _auth;
  @override
  LibraryService get libraryService => _library;
  @override
  StatisticsService get statisticsService => _stats;
  @override
  SnapshotService get snapshotService => _snapshots;
  @override
  ProfileHeaderController get header => _header;

  @override
  void initState() {
    super.initState();
    _auth = getIt<ProfileAuthService>();
    _library = getIt<LibraryService>();
    _stats = getIt<StatisticsService>();
    _snapshots = getIt<SnapshotService>();
    _header = ProfileHeaderController(api: getIt<ProfileApi>());
    _auth.addListener(_onAuthChanged);
    _library.syncStatus.addListener(_onSyncChanged);

    _signedIn = _auth.isLoggedIn;
    profile = _auth.cachedProfile;
    if (profile != null) {
      loading = false;
      loadProfileData();
      _auth
          .fetchProfile(forceRefresh: true)
          .then((p) {
            if (!mounted) return;
            setState(() => profile = p);
            _header.refreshBadges(p);
          })
          .catchError((Object e) {
            _logger.warning('Background profile refresh failed: $e');
          });
    } else if (_signedIn) {
      bootstrap();
    } else {
      loading = false;
    }
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    _library.syncStatus.removeListener(_onSyncChanged);
    _header.dispose();
    super.dispose();
  }

  @override
  Future<void> refresh() =>
      _auth.isLoggedIn ? bootstrap() : Future<void>.value();

  void _onSyncChanged() {
    if (!mounted) return;
    final syncing = _library.syncStatus.value.isSyncing;
    if (_wasSyncing && !syncing && _auth.isLoggedIn) loadProfileData();
    _wasSyncing = syncing;
  }

  void _onAuthChanged() {
    if (!mounted) return;
    final signedIn = _auth.isLoggedIn;
    final signedInNow = signedIn && !_signedIn;
    _signedIn = signedIn;
    setState(() {
      if (signedIn) {
        profile = _auth.cachedProfile ?? profile;
      } else {
        clearProfileData();
      }
    });
    // login() loads by itself; a sign-in from elsewhere is picked up here.
    if (!signedInNow || loading) return;
    if (profile == null) {
      bootstrap();
    } else {
      loadProfileData();
    }
  }

  Future<void> _logout() async {
    final confirmed = await LogoutDialog.showLogoutConfirmationDialog(context);
    if (confirmed != true) return;
    try {
      await _auth.logout();
    } on AppException {
      // logout() logs the cause and wraps every failure in AuthException.
      if (!mounted) return;
      AppSnackBar.show(
        context,
        LocalizationService().translate('logout_failed'),
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([LocalizationService(), SettingsManager()]),
      builder: (context, _) {
        final l10n = LocalizationService();

        if (loading) return const Center(child: MbSpinner());
        if (profile == null) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DesktopPageHeader(title: l10n.translate('profile')),
              Expanded(
                child: error != null
                    ? DesktopEmptyState(
                        icon: Icons.error_outline_rounded,
                        message: error!,
                        action: DesktopPillButton(
                          label: l10n.translate('retry'),
                          onPressed: _auth.isLoggedIn ? bootstrap : login,
                        ),
                      )
                    : DesktopSignInPrompt(
                        message: l10n.translate('login_prompt_profile'),
                        onLogin: login,
                      ),
              ),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DesktopPageHeader(title: l10n.translate('profile')),
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: DesktopTokens.maxPageWidth,
                  ),
                  child: DerivedLayoutBuilder<bool>(
                    derive: (constraints) =>
                        constraints.maxWidth >= _sidebarMinWidth,
                    // One Row in both layouts, so the main column never remounts.
                    builder: (context, sidebar) => Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: _mainColumn(l10n, inline: !sidebar)),
                        if (sidebar)
                          SizedBox(
                            width: _sidebarWidth,
                            child: ListView(
                              padding: const EdgeInsets.only(
                                right: DesktopTokens.pagePadding,
                                bottom: 48,
                              ),
                              children: [
                                _overview(),
                                for (final card in _countCards(l10n)) ...[
                                  const SizedBox(height: 20),
                                  card,
                                ],
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
  static const double _sidebarWidth = 372;
  static const double _sidebarMinWidth = 1080;
}
