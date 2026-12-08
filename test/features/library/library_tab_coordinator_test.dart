import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_keys.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/library/constants/library_screen_constants.dart';
import 'package:mangabaka_app/features/library/controllers/library_tab_coordinator.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final tabs = [for (final tab in LibraryScreenConstants.tabs) tab.key];
  LibraryEntry entry(int i) => LibraryEntry(
    id: 'e$i',
    state: 'reading',
    series: Series.fromJson(Fixtures.seriesJson(i)),
  );

  late TabController controller;
  late LibraryTabCoordinator coordinator;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => '.',
        );
    controller = TabController(length: tabs.length, vsync: const TestVSync());
    coordinator = LibraryTabCoordinator(controller: controller);
  });

  tearDown(() {
    coordinator.dispose();
    controller.dispose();
  });

  Map<String, int> thawsPerTab() {
    final thaws = {for (final tab in tabs) tab: 0};
    for (final tab in tabs) {
      coordinator.frozenOrders[tab]!
        ..apply([entry(1)], 'ctx')
        ..addListener(() => thaws[tab] = thaws[tab]! + 1);
    }
    return thaws;
  }

  test('a settled tab change thaws only the tab left behind', () {
    final thaws = thawsPerTab();

    controller.index = 2;

    expect(coordinator.settleTab(), isTrue);
    expect(thaws.values.where((n) => n > 0).toList(), [1]);
    expect(thaws[tabs[0]], 1);
    expect(coordinator.settleTab(), isFalse);
  });

  test('a tab change still animating thaws nothing', () {
    final thaws = thawsPerTab();

    controller.animateTo(3);

    expect(coordinator.settleTab(), isFalse);
    expect(thaws.values.every((n) => n == 0), isTrue);
  });

  test('thawAll thaws every tab', () {
    final thaws = thawsPerTab();

    coordinator.thawAll();

    expect(thaws.values.every((n) => n == 1), isTrue);
  });

  test('tab contents follow the default library sort', () async {
    SharedPreferences.setMockInitialValues({
      SettingsKeys.librarySort: 'name_desc',
    });
    SettingsManager.resetForTesting();
    await SettingsManager().init();
    final entries = [entry(1), entry(3), entry(4)];

    final sorted = coordinator.filterFor(entries).getFilteredAndSorted();

    expect(sorted.map((e) => e.id), ['e4', 'e1', 'e3']);
  });

  group('with settings loaded', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      SettingsManager.resetForTesting();
      await SettingsManager().init();
    });

    test('a legacy on_hold entry is counted on the paused tab', () {
      final entries = [
        LibraryEntry(
          id: 'e1',
          state: 'on_hold',
          series: Series.fromJson(Fixtures.seriesJson(1)),
        ),
      ];

      final counts = coordinator.countsFor(entries);

      expect(counts['paused'], 1);
      expect(counts.containsKey('on_hold'), isFalse);
    });

    test('the same inputs reuse one filtered result', () {
      final entries = [entry(1), entry(2)];

      final first = coordinator.filterFor(entries);
      expect(identical(coordinator.filterFor(entries), first), isTrue);

      coordinator.setQuery('zzz');
      expect(identical(coordinator.filterFor(entries), first), isFalse);
    });
  });
}
