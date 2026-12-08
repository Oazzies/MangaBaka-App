import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/features/library/models/library_sync_status.dart';
import 'package:mangabaka_app/features/library/widgets/library_status_banners.dart';

void main() {
  testWidgets('an unfinished sync says so and retries the full import', (
    tester,
  ) async {
    var imports = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(ThemePresets.fallback.dark!, showTooltips: false),
        home: Scaffold(
          body: LibraryStatusBanners(
            status: LibrarySyncStatus(),
            isIncomplete: true,
            onRetrySync: () {},
            onDismissError: () {},
            onImportFullLibrary: () => imports++,
          ),
        ),
      ),
    );

    expect(find.text('library_sync_incomplete'), findsOneWidget);
    await tester.tap(find.text('retry'));
    expect(imports, 1);
  });
}
