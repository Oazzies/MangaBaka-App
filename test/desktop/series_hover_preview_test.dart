import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/desktop/widgets/series_hover_preview.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _series = Series.fromJson({
  'id': '7',
  'title': 'Hovered',
  'description': '**Bold** synopsis',
  'genres': ['action'],
  'state': 'active',
  'type': 'manga',
  'status': 'releasing',
  'year': 2020,
});

/// As a v2 list sends it: with a description, without genres.
final _fromList = Series.fromJson({
  'id': '7',
  'titles': [
    {
      'language': 'en',
      'traits': ['official'],
      'title': 'Hovered',
      'is_primary': true,
    },
  ],
  'description': 'Synopsis from the list',
  'state': 'active',
  'type': 'manga',
  'status': 'releasing',
});

Widget _host({bool showSource = true, Series? series}) => MaterialApp(
  home: Scaffold(
    body: Center(
      child: showSource
          ? SeriesHoverPreview(
              series: series ?? _series,
              child: const SizedBox(width: 100, height: 150),
            )
          : const SizedBox.shrink(),
    ),
  ),
);

Future<TestGesture> _mouse(WidgetTester tester) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.addPointer(location: Offset.zero);
  addTearDown(gesture.removePointer);
  return gesture;
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
    final service = SeriesService()..precacheSeries(_series);
    getIt.registerSingleton<SeriesService>(service);
  });

  tearDown(() async {
    SeriesHoverPreviewController.instance.hide();
    await getIt.reset();
  });

  testWidgets('a source leaving mid-dwell cancels its pending preview', (
    tester,
  ) async {
    await tester.pumpWidget(_host());
    final mouse = await _mouse(tester);
    await mouse.moveTo(tester.getCenter(find.byType(SeriesHoverPreview)));

    await tester.pumpWidget(_host(showSource: false));
  });

  testWidgets('a series without genres gets them from the one seen before', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_host(series: _fromList));
    final mouse = await _mouse(tester);
    await mouse.moveTo(tester.getCenter(find.byType(SeriesHoverPreview)));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Action'), findsOneWidget);
    expect(find.textContaining('2020'), findsOneWidget);
  });

  testWidgets('the preview follows the pointer without rebuilding', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_host());
    final mouse = await _mouse(tester);
    final center = tester.getCenter(find.byType(SeriesHoverPreview));
    await mouse.moveTo(center);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 100));

    final synopsis = find.text('Bold synopsis');
    expect(synopsis, findsOneWidget);
    final before = tester.getTopLeft(synopsis);

    final rebuilt = <String>[];
    debugOnRebuildDirtyWidget = (element, _) =>
        rebuilt.add(element.widget.runtimeType.toString());
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    await mouse.moveTo(center + const Offset(20, 10));
    await tester.pump();
    debugOnRebuildDirtyWidget = null;

    expect(tester.getTopLeft(synopsis), before + const Offset(20, 10));
    expect(rebuilt, isNot(contains('_SeriesPreviewCard')));
  });
}
