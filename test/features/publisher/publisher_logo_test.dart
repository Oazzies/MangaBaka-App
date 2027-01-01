import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/fixed_colors.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/features/publisher/models/publisher.dart';
import 'package:mangabaka_app/features/publisher/widgets/publisher_logo.dart';

void main() {
  Future<void> pump(WidgetTester tester, {PublisherLogo? logo}) =>
      tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(inkPalette, showTooltips: false),
          home: Center(
            child: PublisherLogoView(
              publisher: Publisher(
                id: '7',
                type: 'company',
                subType: 'publisher',
                aliases: const [],
                name: 'Shueisha',
                logo: logo,
              ),
            ),
          ),
        ),
      );

  Color? plate(WidgetTester tester) =>
      (tester
                  .widget<Container>(
                    find.descendant(
                      of: find.byType(PublisherLogoView),
                      matching: find.byType(Container),
                    ),
                  )
                  .decoration
              as BoxDecoration?)
          ?.color;

  testWidgets('a logo stands on white, also in a dark theme', (tester) async {
    await pump(
      tester,
      logo: const PublisherLogo(raw: 'https://cdn.example/shueisha.png'),
    );
    expect(plate(tester), FixedColors.logoPlate);
    // Until the logo is there, its place looks like one without a logo.
    final cover = find.descendant(
      of: find.byType(PublisherLogoView),
      matching: find.byType(ColoredBox),
    );
    expect(
      tester.getSize(cover.last),
      tester.getSize(find.byType(PublisherLogoView)),
    );
    expect(
      tester.widget<ColoredBox>(cover.last).color,
      inkPalette.surfaceRaised,
    );
  });

  testWidgets('the letter of a publisher without a logo does not', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('S'), findsOneWidget);
    expect(plate(tester), inkPalette.surfaceRaised);
  });
}
