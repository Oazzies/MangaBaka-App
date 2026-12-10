import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/features/profile/screens/public_profile_screen.dart';
import 'package:mangabaka_app/features/stacks/models/stack_summary.dart';
import 'package:mangabaka_app/features/stacks/screens/stack_detail_screen.dart';
import 'package:mangabaka_app/features/stacks/widgets/stack_card.dart';

import '../../support/fixtures.dart';
import '../../support/test_app.dart';

void main() {
  setUp(() async => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  Future<void> pump(WidgetTester tester, Widget home) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: home,
      ),
    );
    await settle(tester);
  }

  Future<void> tapByline(WidgetTester tester) async {
    final byline = find.textContaining('by k', findRichText: true);
    await tester.tapAt(tester.getTopLeft(byline.first) + const Offset(6, 6));
    await settle(tester);
  }

  testWidgets('a stack card byline opens the author profile', (tester) async {
    await pump(
      tester,
      Scaffold(
        body: Center(
          child: SizedBox(
            width: 200,
            child: StackCard(
              stack: StackSummary.fromJson(Fixtures.stackJson(1)),
            ),
          ),
        ),
      ),
    );
    await tapByline(tester);
    final profile = tester.widget<PublicProfileScreen>(
      find.byType(PublicProfileScreen),
    );
    expect(profile.username, 'curator1');
    expect(find.byType(StackDetailScreen), findsNothing);
    await disposeApp(tester);
  });

  testWidgets('your own byline opens your own profile page', (tester) async {
    final json = Fixtures.stackJson(1);
    json['owner'] = {
      'username': 'Reader_With_A_Long_Username_Too',
      'name': 'k',
    };
    await pump(
      tester,
      Scaffold(
        body: Center(
          child: SizedBox(
            width: 200,
            child: StackCard(stack: StackSummary.fromJson(json)),
          ),
        ),
      ),
    );
    await tapByline(tester);
    final profile = tester.widget<PublicProfileScreen>(
      find.byType(PublicProfileScreen),
    );
    expect(profile.username, isNull);
    await disposeApp(tester);
  });

  testWidgets('a card of a deleted account opens the stack', (tester) async {
    await pump(
      tester,
      Scaffold(
        body: Center(
          child: SizedBox(
            width: 200,
            child: StackCard(
              stack: StackSummary.fromJson(Fixtures.stackJson(5)),
            ),
          ),
        ),
      ),
    );
    await tester.tapAt(
      tester.getTopLeft(find.textContaining('by ', findRichText: true)) +
          const Offset(6, 6),
    );
    await settle(tester);
    expect(find.byType(PublicProfileScreen), findsNothing);
    expect(find.byType(StackDetailScreen), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('the stack detail byline opens the author profile', (
    tester,
  ) async {
    await pump(tester, const StackDetailScreen(stackId: 501));
    await tapByline(tester);
    final profile = tester.widget<PublicProfileScreen>(
      find.byType(PublicProfileScreen),
    );
    expect(profile.username, 'curator1');
    await disposeApp(tester);
  });
}
