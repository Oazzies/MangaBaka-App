import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_dropdown.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_list_controls.dart';
import 'package:mangabaka_app/features/browse/controllers/browse_controller.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/browse/services/browse_search_gateway.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/shared/widgets/app_shortcuts.dart';

class _FakeGateway extends Fake implements BrowseSearchGateway {
  @override
  Future<BrowsePage<Series>> fetchSeries({
    required String query,
    required int page,
    required SearchFilters filters,
    required int alreadyLoaded,
  }) async => const BrowsePage(items: [], total: 0, hasMore: false);
}

Future<void> _pump(WidgetTester tester, BrowseController c) async {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('window_manager'),
    (call) async => call.method == 'isFullScreen' ? false : null,
  );
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: AppConstants.navigatorKey,
      builder: (context, child) => AppShortcuts(child: child!),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: ListenableBuilder(
            listenable: c,
            builder: (context, _) => ValueListenableBuilder<bool>(
              valueListenable: c.sortsByRelevance,
              builder: (context, relevanceOnly, _) => DesktopSortMenu(
                filters: c.currentFilters,
                onChanged: c.updateFilters,
                relevanceOnly: relevanceOnly,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

List<String> _menuLabels(WidgetTester tester) => tester
    .widget<DesktopDropdown<String>>(find.byType(DesktopDropdown<String>))
    .items
    .map((i) => i.label)
    .toList();

String _valueLabel(WidgetTester tester) => tester
    .widget<DesktopDropdown<String>>(find.byType(DesktopDropdown<String>))
    .valueLabel;

void main() {
  late BrowseController controller;

  setUp(() => controller = BrowseController(gateway: _FakeGateway()));
  tearDown(() => controller.dispose());

  testWidgets(
    'a query offers relevance alone and clearing it restores the sort',
    (tester) async {
      controller.updateFilters(SearchFilters(sortBy: 'score_desc'));
      await _pump(tester, controller);
      final menu = tester.element(find.byType(DesktopDropdown<String>));
      expect(_valueLabel(tester), 'rating_desc');
      expect(_menuLabels(tester), contains('title_asc'));

      controller.searchController.text = 'frieren';
      await tester.pump();

      expect(_valueLabel(tester), 'relevance_sort');
      expect(_menuLabels(tester), ['relevance_sort']);
      expect(tester.element(find.byType(DesktopDropdown<String>)), same(menu));

      await tester.tap(find.byType(DesktopDropdown<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('relevance_sort').last);
      await tester.pumpAndSettle();
      expect(controller.currentFilters.sortBy, 'score_desc');

      controller.searchController.clear();
      await tester.pump();

      expect(_valueLabel(tester), 'rating_desc');
      expect(_menuLabels(tester), contains('title_asc'));
      expect(tester.element(find.byType(DesktopDropdown<String>)), same(menu));
    },
  );
}
