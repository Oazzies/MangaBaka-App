import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/widgets/design/mb_screen_header.dart';
import 'package:mangabaka_app/features/home/models/home_section.dart';
import 'package:mangabaka_app/features/home/screens/home_screen.dart';

import '../../support/fake_backend.dart';
import '../../support/fixtures.dart';
import '../../support/test_app.dart';

class _Backend extends FakeBackend {
  @override
  (int, Object?) respond(Uri uri) {
    final path = uri.path;
    if (path.contains('/publishers')) return _list(1, 9, _publisher);
    if (path.endsWith('/readers-also-like')) return _list(70, 80, _liked);
    return super.respond(uri);
  }

  static (int, Object?) _list(int from, int to, Object Function(int) item) => (
    200,
    {
      'data': [for (var i = from; i < to; i++) item(i)],
    },
  );

  static Object _publisher(int i) => {
    'id': i,
    'name': 'Publisher $i',
    'series_count': 100 * i,
  };

  static Object _liked(int i) => {'series': Fixtures.seriesJson(i)};
}

void main() {
  setUpAll(loadAppFonts);
  tearDownAll(() => AppTypography.setTestMode(true));
  tearDown(tearDownEnvironment);

  const phones = {
    'portrait': (Size(400, 4600), 1.0),
    'portrait, large text': (Size(400, 5600), 1.3),
    'landscape, large text': (Size(844, 5600), 1.3),
  };

  for (final signedIn in [true, false]) {
    group('signed ${signedIn ? 'in' : 'out'}', () {
      setUp(() async {
        await setUpEnvironment(Environment(signedIn: signedIn));
        HttpOverrides.global = _Backend();
        final library = Fixtures.library(6);
        final database = getIt<AppDatabase>();
        await database.seriesDao.upsertSeries([
          for (final e in library) e.series,
        ]);
        await database.libraryEntriesDao.upsertLibraryEntries(library);
        await SettingsManager().setFilledHomeSections([
          for (final s in HomeSection.values)
            if (s.comesAndGoes) s.name,
        ]);
      });

      for (final MapEntry(key: name, value: (size, textScale))
          in phones.entries) {
        testWidgets('nothing moves when Home finishes loading, $name', (
          tester,
        ) async {
          tester.view
            ..devicePixelRatio = 1
            ..physicalSize = size;
          tester.platformDispatcher.textScaleFactorTestValue = textScale;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

          List<double> sections() => [
            for (final e in find.byType(MbSectionHeader).evaluate())
              (e.renderObject! as RenderBox).localToGlobal(Offset.zero).dy,
          ];
          final loading = sections();
          expect(loading.length, greaterThan(5));

          await settle(tester);
          await settle(tester);
          expect(find.text('OYASUMI PUNPUN'), findsWidgets);
          expect(find.text('Publisher 1'), findsOneWidget);
          for (final key in ['home_your_week', 'home_followed_stacks']) {
            final title = LocalizationService().translate(key).toUpperCase();
            expect(find.text(title), signedIn ? findsOneWidget : findsNothing);
          }
          expect(
            find.textContaining('BECAUSE YOU READ'),
            signedIn ? findsOneWidget : findsNothing,
          );
          expect(sections(), loading);
          await disposeApp(tester);
        });
      }
    });
  }
}
