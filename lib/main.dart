import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mangabaka_app/core/app_bootstrap.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/palette/mb_palette.dart';
import 'package:mangabaka_app/core/theme/theme_controller.dart';
import 'package:mangabaka_app/core/widgets/selector_builder.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_window_frame.dart';
import 'package:mangabaka_app/features/home_widget/screens/home_widget_navigation.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/navigation/screens/animated_splash_screen.dart';
import 'package:mangabaka_app/features/navigation/screens/main_screen.dart';
import 'package:mangabaka_app/features/navigation/screens/onboarding_screen.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/profile/widgets/login/browser_sign_in_prompt.dart';
import 'package:mangabaka_app/features/updates/services/update_service.dart';
import 'package:mangabaka_app/features/updates/widgets/update_dialog.dart';
import 'package:mangabaka_app/shared/widgets/app_shortcuts.dart';
import 'package:window_manager/window_manager.dart';

Future<void> main() async {
  await AppBootstrap.run();
  await getIt<LibraryService>().waitingEdits.start();
  unawaited(HomeWidgetNavigation.listen());
  // The default 100-image cache is smaller than one screen of covers; scrolling back re-decoded them.
  PaintingBinding.instance.imageCache
    ..maximumSize = 1200
    ..maximumSizeBytes = 300 << 20;
  runApp(const MangaBakaApp());
}

/// Started by `WidgetBridge.kt`, in an engine without a screen.
@pragma('vm:entry-point')
Future<void> homeWidgetMain() => AppBootstrap.runHomeWidget();

class MangaBakaApp extends StatefulWidget {
  const MangaBakaApp({super.key});

  @override
  State<MangaBakaApp> createState() => _MangaBakaAppState();
}

class _MangaBakaAppState extends State<MangaBakaApp> {
  final ThemeController _themes = ThemeController();

  /// One ThemeData per brightness: building it is costly and the palette rarely changes.
  final Map<Brightness, (MbPalette, bool, ThemeData)> _cache = {};

  bool _showSplash = true;

  ThemeData _themeFor(MbPalette palette, bool showTooltips) {
    final cached = _cache[palette.brightness];
    if (cached != null && cached.$1 == palette && cached.$2 == showTooltips) {
      return cached.$3;
    }
    final theme = AppTheme.build(palette, showTooltips: showTooltips);
    _cache[palette.brightness] = (palette, showTooltips, theme);
    return theme;
  }

  MbPalette? _lastPalette;

  @override
  void initState() {
    super.initState();
    _themes.addListener(_onThemeChanged);
    final settings = SettingsManager();
    // Signed in implies onboarded, so a returning user who cleared settings skips onboarding.
    if (getIt<ProfileAuthService>().isLoggedIn &&
        !settings.hasCompletedOnboarding) {
      settings.setHasCompletedOnboarding(true);
    }
    _lastPalette = _themes.current;
    _syncWindowBackground(_themes.current);
  }

  @override
  void dispose() {
    _themes.removeListener(_onThemeChanged);
    super.dispose();
  }

  void _onThemeChanged() {
    final palette = _themes.current;
    if (palette == _lastPalette) return;
    _lastPalette = palette;
    AppTheme.applySystemOverlay(palette);
    _syncWindowBackground(palette);
  }

  /// Without it a resize flashes the previous theme's colour behind the first frame.
  void _syncWindowBackground(MbPalette palette) {
    if (!(Platform.isWindows || Platform.isMacOS || Platform.isLinux)) return;
    windowManager.setBackgroundColor(palette.background).ignore();
  }

  Future<void> _checkForAppUpdate() async {
    final service = getIt<UpdateService>();
    if (!service.shouldPrompt()) return;
    final release = await service.checkForUpdate();
    if (release == null) return;
    final context = AppConstants.navigatorKey.currentContext;
    if (context == null || !context.mounted) return;
    await UpdateDialog.show(context, release);
  }

  void _onSplashComplete({required bool isPastOnboarding}) {
    setState(() => _showSplash = false);
    // Never over onboarding: an update prompt is the wrong first thing to see.
    if (isPastOnboarding) _checkForAppUpdate();
  }

  @override
  Widget build(BuildContext context) {
    final settings = SettingsManager();
    return SelectorBuilder(
      listenable: Listenable.merge([settings, _themes]),
      select: () => (
        // Not the live sign-in state: signing in mid-onboarding must not skip its remaining steps.
        isPastOnboarding: settings.hasCompletedOnboarding,
        showTooltips: settings.showTooltips,
        light: _themes.lightPalette,
        dark: _themes.darkPalette,
        mode: _themes.materialThemeMode,
        current: _themes.current,
      ),
      builder: (context, app) {
        final isPastOnboarding = app.isPastOnboarding;

        return ExcludeSemantics(
          // The Windows web-view emits an accessibility warning with no widget-level fix.
          excluding: Platform.isWindows,
          child: MaterialApp(
            navigatorKey: AppConstants.navigatorKey,
            title: AppConstants.appName,
            debugShowCheckedModeBanner: false,
            theme: _themeFor(app.light, app.showTooltips),
            darkTheme: _themeFor(app.dark, app.showTooltips),
            themeMode: app.mode,
            builder: (context, child) => DesktopLayoutScope(
              child: DesktopWindowFrame(
                child: BrowserSignInPrompt(
                  auth: getIt<ProfileAuthService>(),
                  child: AppShortcuts(child: child!),
                ),
              ),
            ),
            home: AnnotatedRegion<SystemUiOverlayStyle>(
              value: AppTheme.overlayFor(app.current),
              child: Stack(
                children: [
                  if (isPastOnboarding)
                    MainScreen()
                  else
                    const OnboardingScreen(),
                  if (_showSplash)
                    AnimatedSplashOverlay(
                      onComplete: () =>
                          _onSplashComplete(isPastOnboarding: isPastOnboarding),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
