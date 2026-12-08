import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/series/models/series_cover.dart';
import 'package:mangabaka_app/features/series/screens/full_screen_image_screen.dart';
import 'package:mangabaka_app/features/series/widgets/tabs/series_cover_item.dart';
import 'package:mangabaka_app/features/series/widgets/tabs/series_covers_tab.dart';
import 'package:shared_preferences/shared_preferences.dart';

SeriesCover _cover(String name) => SeriesCover(
  type: 'volume',
  index: name,
  url: 'https://img.test/$name-raw.jpg',
  urlX250: 'https://img.test/$name-250.jpg',
);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SettingsManager().init();
  });

  Future<void> pumpTab(WidgetTester tester, List<SeriesCover> covers) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: SeriesCoversTab(covers: covers)),
          ),
        ),
      );

  testWidgets('the grid shows a sized thumbnail, not the original', (
    tester,
  ) async {
    await pumpTab(tester, [_cover('a')]);

    final item = tester.widget<HoverableCoverItem>(
      find.byType(HoverableCoverItem),
    );
    expect(item.thumbnailUrl, 'https://img.test/a-250.jpg');
    expect(item.viewerUrls, ['https://img.test/a-raw.jpg']);
  });

  testWidgets('a cover with no image does not shift the viewer', (
    tester,
  ) async {
    await pumpTab(tester, [
      SeriesCover(index: 'none'),
      _cover('a'),
      _cover('b'),
    ]);

    final items = tester
        .widgetList<HoverableCoverItem>(find.byType(HoverableCoverItem))
        .toList();
    expect(items.map((i) => i.viewerIndex), [-1, 0, 1]);
    expect(items.last.viewerTitles, hasLength(2));

    await tester.tap(find.byType(HoverableCoverItem).last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    final viewer = tester.widget<FullScreenImageScreen>(
      find.byType(FullScreenImageScreen),
    );
    expect(viewer.imageUrls[viewer.initialIndex], 'https://img.test/b-raw.jpg');
  });
}
