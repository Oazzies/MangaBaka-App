import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/profile/widgets/dialogs/general_settings_dialogs.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _open(
  WidgetTester tester,
  void Function(BuildContext) open, {
  Size size = const Size(430, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.build(inkPalette, showTooltips: false),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => open(context),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  late LocalizationService l10n;

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
    LocalizationService.resetForTesting();
    l10n = LocalizationService();
    await l10n.init();
  });

  tearDown(() => DesktopLayout.debugOverride = null);

  testWidgets('a settings picker shows its subtitle and saves the choice', (
    tester,
  ) async {
    await _open(
      tester,
      GeneralSettingsDialogs.showProgressOverflowSelectionDialog,
    );

    expect(
      find.text(l10n.translate('progress_overflow').toUpperCase()),
      findsOneWidget,
    );
    expect(
      find.text(l10n.translate('progress_overflow_subtitle')),
      findsOneWidget,
    );

    await tester.tap(find.text(l10n.translate('progress_overflow_always')));
    await tester.pumpAndSettle();

    expect(SettingsManager().progressOverflow, ProgressOverflowMode.always);
    expect(find.byType(BottomSheet), findsNothing);
  });

  for (final desktop in [false, true]) {
    testWidgets('the library sort picker scrolls to its last option '
        '(${desktop ? 'desktop dialog' : 'phone sheet'})', (tester) async {
      DesktopLayout.debugOverride = desktop;
      await _open(
        tester,
        GeneralSettingsDialogs.showLibrarySortSelectionDialog,
        size: desktop ? const Size(1100, 500) : const Size(430, 500),
      );
      expect(find.byType(desktop ? Dialog : BottomSheet), findsOneWidget);

      final lastKey = GeneralSettingsDialogs.librarySortOptions().keys.last;
      final last = find.text(
        GeneralSettingsDialogs.getLibrarySortName(lastKey),
      );
      await tester.scrollUntilVisible(
        last,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(last);
      await tester.pumpAndSettle();
      await tester.tap(last);
      await tester.pumpAndSettle();

      expect(SettingsManager().librarySort, lastKey);
    });
  }
}
