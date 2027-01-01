import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/network/paged_list.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/stacks/controllers/stack_status_controller.dart';
import 'package:mangabaka_app/features/stacks/models/stack_summary.dart';
import 'package:mangabaka_app/features/stacks/screens/my_stacks_screen.dart';
import 'package:mangabaka_app/features/stacks/screens/stack_editor_screen.dart';
import 'package:mangabaka_app/features/stacks/services/stack_service.dart';

import '../../support/test_app.dart';
import 'fake_stack_service.dart';
import 'stack_fixtures.dart';

class _DeletableStacks extends FakeStacksService {
  final List<int> ids = [1, 2];

  @override
  Future<PagedList<StackSummary>> mine({int page = 1, int limit = 24}) async =>
      PagedList([
        for (final id in ids) StackSummary.fromJson(stackSummaryJson(id: id)),
      ], hasNext: false);

  @override
  Future<void> delete(int id) async => ids.remove(id);
}

void main() {
  setUpAll(loadAppFonts);
  setUp(() async {
    await setUpEnvironment(const Environment());
    final stacks = _DeletableStacks();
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

  testWidgets('a deleted stack leaves My Stacks', (tester) async {
    DesktopLayout.debugOverride = false;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(412, 1400);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: const MyStacksScreen(),
      ),
    );
    await tick(tester);
    expect(find.text('Stack 2'), findsOneWidget);

    unawaited(
      StackEditorScreen.open(
        tester.element(find.byType(MyStacksScreen)),
        stackId: 2,
      ),
    );
    await tick(tester);
    final delete = find.text(LocalizationService().translate('stacks_delete'));
    await tester.ensureVisible(delete.first);
    await tester.tap(delete.first);
    await tick(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextButton).last,
      ),
    );
    await tick(tester);
    await tick(tester);

    expect(find.byType(StackEditorScreen), findsNothing);
    expect(find.text('Stack 1'), findsOneWidget);
    expect(find.text('Stack 2'), findsNothing);
    await disposeApp(tester);
  });
}
