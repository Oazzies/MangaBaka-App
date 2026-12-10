import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/features/profile/models/block_config_schema.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/config_field_input.dart';

import '../../support/profile_catalog_fixtures.dart';
import '../../support/test_app.dart';

void main() {
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  testWidgets('a choice left unset shows the default the server uses', (
    tester,
  ) async {
    final field = BlockConfigSchema.fromJson(
      ProfileCatalogFixtures.type('library_row')['config_schema']
          as Map<String, dynamic>,
    ).fields.firstWhere((f) => f.name == 'sort_by');
    expect(field.defaultValue, 'default');
    expect(field.options.first, isNot('default'));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: Scaffold(
          body: ConfigFieldInput(field: field, value: null, onChanged: (_) {}),
        ),
      ),
    );
    final l10n = LocalizationService();
    expect(find.text(l10n.translate('profile_row_default')), findsOneWidget);
    expect(
      find.text(l10n.translate('profile_row_${field.options.first}')),
      findsNothing,
    );
  });
}
