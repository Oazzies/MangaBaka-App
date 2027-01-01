import 'package:drift/drift.dart' show Value;
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/theme_controller.dart';
import 'package:mangabaka_app/features/home_widget/models/widget_snapshot.dart';
import 'package:mangabaka_app/features/home_widget/services/widget_covers.dart';
import 'package:mangabaka_app/features/home_widget/services/widget_library.dart';
import 'package:mangabaka_app/features/home_widget/services/widget_snapshots.dart';
import 'package:mangabaka_app/features/profile/services/auth/library_owner.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../library/library_crud_test_harness.dart';

class _Covers extends WidgetCovers {
  @override
  Future<String?> pathOf(String url) async => url == 'url' ? '/covers/1' : null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final h = LibraryCrudTestHarness();
  final settings = SettingsManager();
  late WidgetSnapshots snapshots;

  setUp(() async {
    await h.setUp();
    SharedPreferences.setMockInitialValues({LibraryOwner.ownerKey: 'me'});
    ThemeController.resetForTesting();
    LocalizationService.resetForTesting();
    await settings.init();
    await settings.setContentPreferences(const []);
    await LocalizationService().init();
    ThemeController().init();
    await h.auth.restoreSession();
    snapshots = WidgetSnapshots(
      library: WidgetLibrary(h.db),
      covers: _Covers(),
      auth: h.auth,
    );
  });
  tearDown(() async {
    ThemeController.resetForTesting();
    await h.tearDown();
  });

  Future<WidgetRow> only() async => (await snapshots.read()).rows.single;

  test('a series shows how far it was read', () async {
    await h.seedEntry('1', chapter: 45, totalChapters: '120', volume: 4);
    final snapshot = await snapshots.read();
    expect(snapshot.view, WidgetView.rows);
    expect(snapshot.account, 'me');
    expect(snapshot.addLabel, 'Add a chapter to {title}');
    final row = snapshot.rows.single;
    expect(row.seriesId, '1');
    expect(row.title, 'Series 1');
    expect(row.coverPath, '/covers/1');
    expect(row.progress, 'Ch. {value} / 120');
    expect((row.value, row.isVolume, row.isBlurred), (45, false, false));
  });

  test('or how many volumes', () async {
    await settings.setLibraryProgressType(LibraryProgressType.volumes);
    await h.seedEntry('1', chapter: 45, totalChapters: '120', volume: 4);
    final snapshot = await snapshots.read();
    expect(snapshot.addLabel, 'Add a volume to {title}');
    expect(snapshot.rows.single.progress, 'Vol. {value}');
    expect(snapshot.rows.single.value, 4);
    expect(snapshot.rows.single.isVolume, isTrue);
  });

  test('a series not started is at 0', () async {
    await h.seedEntry('1');
    expect((await only()).value, 0);
  });

  test('last updated first, and no more than fit', () async {
    for (var i = 1; i <= 25; i++) {
      await h.seedEntry('$i');
      await (h.db.update(h.db.libraryEntriesTable)
            ..where((t) => t.seriesId.equals('$i')))
          .write(LibraryEntriesTableCompanion(updatedAtMs: Value(i * 1000)));
    }
    expect(
      [for (final row in (await snapshots.read()).rows) row.seriesId],
      [for (var i = 25; i > 5; i--) '$i'],
    );
  });

  group('content ratings', () {
    setUp(() async {
      for (final (id, rating) in const [('1', 'safe'), ('2', 'pornographic')]) {
        await h.seedEntry(id);
        await (h.db.update(h.db.seriesTable)..where((t) => t.id.equals(id)))
            .write(SeriesTableCompanion(contentRating: Value(rating)));
      }
    });

    test('one the app hides is left out', () async {
      await settings.setContentPreferences(['safe']);
      expect((await only()).seriesId, '1');
    });

    test('one the app blurs is blurred', () async {
      await settings.setContentPreferences([
        'safe',
        'suggestive',
        'erotica',
        'pornographic',
      ]);
      await settings.setBlurredContentRatings(['pornographic']);
      expect(
        {
          for (final row in (await snapshots.read()).rows)
            row.seriesId: row.isBlurred,
        },
        {'1': false, '2': true},
      );
    });
  });

  test('signed out there is only the way to sign in', () async {
    await h.seedEntry('1');
    h.storage.values.clear();
    await h.auth.restoreSession();
    final snapshot = await snapshots.read();
    expect(snapshot.view, WidgetView.signedOut);
    expect(snapshot.rows, isEmpty);
    expect(snapshot.account, isNull);
    expect((snapshot.message, snapshot.button), ('', 'Sign in'));
  });

  test('with nothing in Reading it says so', () async {
    await h.seedEntry('1', state: 'completed');
    final snapshot = await snapshots.read();
    expect(snapshot.view, WidgetView.empty);
    expect(snapshot.account, 'me');
    expect(
      (snapshot.message, snapshot.button),
      ('Nothing in Reading', 'Open library'),
    );
  });

  test('takes the colours of the app', () async {
    final themes = ThemeController();
    int surface(WidgetSnapshot s, String side) =>
        (s.toJson()[side]! as Map)['surface'] as int;
    int argb(Color color) => color.toARGB32();

    await settings.setThemeMode(AppThemeMode.light);
    var snapshot = await snapshots.read();
    expect(surface(snapshot, 'light'), argb(themes.lightPalette.surface));
    expect(surface(snapshot, 'dark'), argb(themes.lightPalette.surface));

    await settings.setThemeMode(AppThemeMode.system);
    snapshot = await snapshots.read();
    expect(surface(snapshot, 'light'), argb(themes.lightPalette.surface));
    expect(surface(snapshot, 'dark'), argb(themes.darkPalette.surface));
    expect(surface(snapshot, 'light'), isNot(surface(snapshot, 'dark')));
  });

  group('the last chapter', () {
    Future<(int?, bool)> end({
      int value = 90,
      int? total = 91,
      String status = 'completed',
      AutoCompleteProgressMode completes = AutoCompleteProgressMode.prompt,
      ProgressOverflowMode overflow = ProgressOverflowMode.always,
    }) async {
      await settings.setAutoCompleteSeriesStatus(completes);
      await settings.setProgressOverflow(overflow);
      return WidgetSnapshots.endOf(
        value: value,
        total: total,
        seriesStatus: status,
      );
    }

    test('ends in the question of the app', () async {
      expect(await end(), (91, true));
      expect(await end(value: 91), (91, true));
    });

    test('is none of a series without a known end', () async {
      expect(await end(total: null), (null, false));
    });

    test('of a series still running follows the overflow setting', () async {
      expect(await end(status: 'releasing'), (null, false));
      for (final overflow in const [
        ProgressOverflowMode.never,
        ProgressOverflowMode.prompt,
      ]) {
        expect(await end(status: 'releasing', overflow: overflow), (91, false));
      }
    });

    for (final mode in const [
      AutoCompleteProgressMode.always,
      AutoCompleteProgressMode.never,
    ]) {
      test('asks nothing when completing is set to ${mode.name}', () async {
        expect(
          await end(completes: mode, overflow: ProgressOverflowMode.never),
          (91, false),
        );
        expect(await end(completes: mode), (null, false));
      });
    }

    test('past it a +1 is never taken back', () async {
      expect(await end(value: 95, overflow: ProgressOverflowMode.never), (
        95,
        false,
      ));
    });
  });
}
