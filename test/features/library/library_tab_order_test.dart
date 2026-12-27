import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/library/constants/library_screen_constants.dart';
import 'package:mangabaka_app/features/library/controllers/library_tab_coordinator.dart';
import 'package:mangabaka_app/features/library/models/library_tab_order.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final initial = [for (final tab in LibraryScreenConstants.tabs) tab.key];
  List<String> keys(Iterable<LibraryTabDefinition> tabs) => [
    for (final tab in tabs) tab.key,
  ];

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
  });

  test('is the usual order until the user changes it', () {
    expect(keys(LibraryTabOrder.stored), initial);
  });

  test('is kept, and forgotten again once it is the usual one', () async {
    final moved = LibraryTabOrder.moved(LibraryTabOrder.stored, 3, 0);
    await LibraryTabOrder.store(moved);
    expect(keys(LibraryTabOrder.stored).take(3), [
      'plan_to_read',
      'reading',
      'paused',
    ]);

    await LibraryTabOrder.store(LibraryScreenConstants.tabs);
    expect(SettingsManager().libraryTabOrder, isEmpty);
  });

  test('survives unknown, repeated and missing statuses', () {
    final order = keys(
      LibraryTabOrder.of(['dropped', 'gone', 'reading', 'dropped']),
    );
    expect(order.toSet(), initial.toSet());
    expect(order, hasLength(initial.length));
    expect(order.first, 'dropped');
    expect(
      order.indexOf('paused'),
      order.indexOf('reading') + 1,
      reason: 'a status that was never placed follows its usual neighbour',
    );
  });

  test('the open tab stays open when it gets another place', () {
    final controller = TabController(
      length: initial.length,
      vsync: const TestVSync(),
    );
    final tabs = LibraryTabCoordinator(controller: controller);
    addTearDown(controller.dispose);
    addTearDown(tabs.dispose);
    controller.index = initial.indexOf('completed');
    tabs.settleTab();

    tabs.arrange(LibraryTabOrder.of(['completed', 'reading']));
    expect(tabs.currentKey, 'completed');
    expect(controller.index, 0);
    expect(tabs.settleTab(), isFalse, reason: 'no tab was left');
  });
}
