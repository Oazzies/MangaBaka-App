import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/library/constants/library_screen_constants.dart';
import 'package:mangabaka_app/features/library/controllers/library_search.dart';
import 'package:mangabaka_app/features/library/controllers/library_tab_coordinator.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TabController tabController;
  late LibraryTabCoordinator tabs;
  late LibrarySearch search;
  final filters = SearchFilters(status: ['completed']);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SettingsManager().init();
    tabController = TabController(
      length: LibraryScreenConstants.tabs.length,
      vsync: const TestVSync(),
    );
    tabs = LibraryTabCoordinator(controller: tabController);
    search = LibrarySearch(tabs);
  });

  tearDown(() {
    search.dispose();
    tabs.dispose();
    tabController.dispose();
  });

  void type(String value) {
    search.text.text = value;
    search.setQuery(value);
  }

  for (final position in [
    LibrarySearchPosition.top,
    LibrarySearchPosition.bottom,
  ]) {
    test('${position.name}: always shown, leaving keeps the filters', () async {
      await SettingsManager().setLibrarySearchPosition(position);
      expect(search.isShown, isTrue);
      expect(search.isActive, isFalse);

      type('frieren');
      search.setFilters(filters);
      expect(search.isActive, isTrue);
      expect(tabs.query, 'frieren');

      search.exit();
      expect(search.isShown, isTrue);
      expect(search.isActive, isFalse);
      expect(search.text.text, isEmpty);
      expect(tabs.query, isEmpty);
      expect(tabs.filters.isEmpty, isFalse);
    });
  }

  test('behind its icon: shown until left, which clears everything', () async {
    await SettingsManager().setLibrarySearchPosition(
      LibrarySearchPosition.icon,
    );
    expect(search.isShown, isFalse);

    search.open();
    expect(search.isShown, isTrue);
    expect(search.isActive, isTrue);

    type('frieren');
    search
      ..setFilters(filters)
      ..exit();
    expect(search.isShown, isFalse);
    expect(search.isActive, isFalse);
    expect(tabs.query, isEmpty);
    expect(tabs.filters.isEmpty, isTrue);
  });

  test('a search that moves behind its icon stays open until left', () async {
    await SettingsManager().setLibrarySearchPosition(LibrarySearchPosition.top);
    type('frieren');
    await SettingsManager().setLibrarySearchPosition(
      LibrarySearchPosition.icon,
    );
    expect(search.isShown, isTrue);
    type('');
    expect(search.isShown, isTrue);
    search.exit();
    expect(search.isShown, isFalse);
  });

  test('a field opened from its icon is closed again after a move', () async {
    await SettingsManager().setLibrarySearchPosition(
      LibrarySearchPosition.icon,
    );
    search.open();
    await SettingsManager().setLibrarySearchPosition(LibrarySearchPosition.top);
    await SettingsManager().setLibrarySearchPosition(
      LibrarySearchPosition.icon,
    );
    expect(search.isShown, isFalse);
  });
}
