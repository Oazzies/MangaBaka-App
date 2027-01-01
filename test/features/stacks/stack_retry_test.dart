import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/network/paged_list.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/stacks/controllers/stack_status_controller.dart';
import 'package:mangabaka_app/features/stacks/models/stack_detail.dart';
import 'package:mangabaka_app/features/stacks/models/stack_summary.dart';
import 'package:mangabaka_app/features/stacks/screens/stack_detail_screen.dart';
import 'package:mangabaka_app/features/stacks/screens/stacks_hub_screen.dart';
import 'package:mangabaka_app/features/stacks/services/stack_service.dart';
import 'package:mangabaka_app/features/stacks/widgets/stacks_grid.dart';

import '../../support/test_app.dart';
import 'fake_stack_service.dart';
import 'stack_fixtures.dart';

class _FailingStacks extends FakeStacksService {
  bool fail = true;
  Completer<void>? hold;

  Future<void> _answer() async {
    if (fail) throw Exception('offline');
    await hold?.future;
  }

  @override
  Future<StackDetail> fetch(int id) async {
    await _answer();
    return super.fetch(id);
  }

  @override
  Future<PagedList<StackSummary>> browse({
    int page = 1,
    int limit = 24,
    bool featured = false,
  }) async {
    await _answer();
    return super.browse(page: page, limit: limit, featured: featured);
  }
}

void main() {
  late _FailingStacks stacks;

  setUpAll(loadAppFonts);
  setUp(() async {
    await setUpEnvironment(const Environment());
    stacks = _FailingStacks();
    await getIt.unregister<StackService>();
    await getIt.unregister<StackStatusController>();
    getIt
      ..registerSingleton<StackService>(stacks)
      ..registerSingleton<StackStatusController>(
        StackStatusController(
          service: stacks,
          auth: getIt<ProfileAuthService>(),
        ),
      );
  });
  tearDown(tearDownEnvironment);

  // Not `settle`: in real time the covers would start to download.
  Future<void> tick(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  final newestSkeleton = find.descendant(
    of: find.byType(SliverStackGrid),
    matching: find.byType(StackCardSkeleton),
  );

  for (final (name, screen, busy, loaded) in [
    (
      'a stack',
      const StackDetailScreen(stackId: 18),
      find.byType(MbSpinner),
      find.text('Return by death', findRichText: true),
    ),
    (
      'a stack opened from a card',
      StackDetailScreen(
        stackId: 18,
        initial: StackSummary.fromJson(stackSummaryJson(id: 18)),
      ),
      find.byType(MbSpinner),
      find.text('Return by death', findRichText: true),
    ),
    (
      'the Stacks page',
      const StacksHubScreen(),
      newestSkeleton,
      find.text('Stack 100'),
    ),
  ]) {
    testWidgets('Retry on $name shows that it is trying', (tester) async {
      DesktopLayout.debugOverride = false;
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(412, 2000);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(inkPalette, showTooltips: false),
          home: screen,
        ),
      );
      await tick(tester);
      final retry = find.text(LocalizationService().translate('retry'));
      expect(busy, findsNothing);

      stacks
        ..fail = false
        ..hold = Completer();
      await tester.tap(retry);
      await tick(tester);
      expect(retry, findsNothing);
      expect(busy, findsWidgets);

      stacks.hold!.complete();
      await tick(tester);
      expect(busy, findsNothing);
      expect(loaded, findsWidgets);
      await disposeApp(tester);
    });
  }
}
