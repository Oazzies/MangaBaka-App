import 'package:mangabaka_app/features/profile/controllers/profile_header_controller.dart';
import 'package:mangabaka_app/features/profile/models/profile_details.dart';
import 'package:mangabaka_app/features/profile/services/profile_api.dart';
import 'package:mangabaka_app/features/activity/widgets/recent_activity_section.dart';
import 'package:mangabaka_app/features/profile/screens/profile_editor_screen.dart';
import 'package:mangabaka_app/features/profile/screens/public_profile_screen.dart';
import 'package:mangabaka_app/features/profile/services/snapshot_service.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_header.dart';
import 'package:mangabaka_app/shared/widgets/app_shortcuts.dart';
import 'package:mangabaka_app/features/profile/services/statistics_service.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/features/navigation/widgets/settings_app_bar_button.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/profile/widgets/login/mb_login_prompt.dart';
import 'package:mangabaka_app/features/profile/widgets/public/public_profile_body.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/profile_statistics_section.dart';
import 'package:mangabaka_app/features/profile/widgets/snapshot/profile_snapshot_section.dart';
import 'package:mangabaka_app/features/profile/mixins/profile_data_mixin.dart';
import 'package:mangabaka_app/features/profile/screens/my_stacks_owner.dart';
import 'package:mangabaka_app/features/profile/screens/recent_activity_owner.dart';
import 'package:mangabaka_app/features/profile/screens/year_in_review_owner.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/core/widgets/design/mb_refresh_indicator.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with
        ProfileDataMixin,
        RecentActivityOwner,
        MyStacksOwner,
        YearInReviewOwner {
  static final _logger = LoggingService.logger;
  late final ProfileAuthService _auth;
  late final LibraryService _libraryService;
  late final StatisticsService _statisticsService;
  late final SnapshotService _snapshotService;
  late final ProfileHeaderController _header;

  bool _wasSyncing = false;
  bool _signedIn = false;

  /// Unseen in the tab stack until first shown; nothing is fetched before that.
  bool _activated = false;

  @override
  ProfileAuthService get auth => _auth;

  @override
  LibraryService get libraryService => _libraryService;

  @override
  StatisticsService get statisticsService => _statisticsService;

  @override
  SnapshotService get snapshotService => _snapshotService;

  @override
  ProfileHeaderController get header => _header;

  @override
  void initState() {
    super.initState();
    _auth = getIt<ProfileAuthService>();
    _auth.addListener(_onAuthStateChanged);
    _libraryService = getIt<LibraryService>();
    _libraryService.syncStatus.addListener(_onSyncStatusChanged);
    _statisticsService = getIt<StatisticsService>();
    _snapshotService = getIt<SnapshotService>();
    _header = ProfileHeaderController(
      api: getIt<ProfileApi>(),
      profile: _auth.cachedProfile,
    );

    _signedIn = _auth.isLoggedIn;
    profile = _auth.cachedProfile;
    loading = _signedIn && profile == null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_activated || !Visibility.of(context)) return;
    _activated = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _activate();
    });
  }

  void _activate() {
    _logger.info('Profile screen activated');
    if (!_auth.isLoggedIn) return;
    if (profile == null) {
      bootstrap();
      return;
    }
    // It can arrive after initState, which then still counted it as missing.
    if (loading) setState(() => loading = false);
    loadProfileData();
    _auth
        .fetchProfile(forceRefresh: true)
        .then((p) {
          if (!mounted) return;
          setState(() => profile = p);
          _header.refreshBadges(p);
        })
        .catchError((Object e) {
          _logger.warning('Silently refreshing profile data failed: $e');
        });
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthStateChanged);
    _libraryService.syncStatus.removeListener(_onSyncStatusChanged);
    _header.dispose();
    super.dispose();
  }

  void _onSyncStatusChanged() {
    if (!mounted) return;
    final isSyncing = _libraryService.syncStatus.value.isSyncing;
    if (_activated && _wasSyncing && !isSyncing && _auth.isLoggedIn) {
      _logger.info('Library sync completed. Refreshing profile statistics.');
      loadProfileData();
    }
    _wasSyncing = isSyncing;
  }

  void _onAuthStateChanged() {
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
    // login() loads by itself; a sign-in from another tab is picked up here.
    if (!signedInNow || !_activated || loading) return;
    if (profile == null) {
      bootstrap();
    } else {
      loadProfileData();
    }
  }

  Future<void> _editProfile() async {
    final saved = await ProfileEditorScreen.openGated(context, _auth);
    if (saved != null) _header.show(saved);
  }

  Widget _buildBody(LocalizationService l10n) {
    if (loading) return const Center(child: MbSpinner());
    if (profile == null) {
      final error = this.error;
      if (error != null && _auth.isLoggedIn) {
        return PublicProfileMessage(message: error, onRetry: bootstrap);
      }
      return MBLoginPrompt(
        onLogin: login,
        message: error ?? l10n.translate('login_prompt_profile'),
      );
    }

    return MbRefreshIndicator(
      onRefresh: bootstrap,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),
            ListenableBuilder(
              listenable: _header,
              builder: (context, _) => ProfileHeader(
                user: ProfileUser.fromSession(profile!),
                details: _header.details,
                badges: _header.badges,
                actions: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    MbPill(
                      label: l10n.translate('profile_edit'),
                      icon: Icons.edit_rounded,
                      onTap: _editProfile,
                    ),
                    MbPill(
                      label: l10n.translate('profile_view_public'),
                      icon: Icons.public_rounded,
                      onTap: () => PublicProfileScreen.openMine(context),
                    ),
                  ],
                ),
              ),
            ),
            featuredYearInReview,
            const SizedBox(height: 24),
            ProfileStatisticsSection(
              totalSeries: totals.totalSeries,
              chaptersRead: totals.chaptersRead,
              volumesRead: totals.volumesRead,
              meanScore: totals.meanScore,
            ),
            const SizedBox(height: 16),
            myStacks,
            const SizedBox(height: 24),
            RecentActivitySection(controller: recentActivity),
            const SizedBox(height: 24),
            ProfileSnapshotSection(
              recentlyChanged: recentlyChanged,
              hasMoreChanged: hasMoreChanged,
              onFetchMoreChanged: () => fetchRecentlyChanged(),
              recentlyAdded: recentlyAdded,
              hasMoreAdded: hasMoreAdded,
              onFetchMoreAdded: () => fetchRecentlyAdded(),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LocalizationService(),
      builder: (context, _) {
        final l10n = LocalizationService();

        return Scaffold(
          backgroundColor: context.colors.background,
          appBar: AppBar(
            centerTitle: true,
            title: Text(
              l10n.translate('profile').toUpperCase(),
              style: AppTypography.display(
                color: context.colors.text,
                fontSize: 20,
              ),
            ),
            actions: [
              const SettingsAppBarButton(),
              const SizedBox(width: 4),
            ],
          ),
          body: Actions(
            actions: <Type, Action<Intent>>{
              RefreshIntent: CallbackAction<RefreshIntent>(
                onInvoke: (_) {
                  bootstrap();
                  return null;
                },
              ),
            },
            child: WidgetUtils.responsiveConstraint(_buildBody(l10n)),
          ),
        );
      },
    );
  }
}
