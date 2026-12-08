import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/series_list_deps.dart';
import 'package:mangabaka_app/features/series/widgets/entry_list_item.dart';
import 'package:mangabaka_app/features/series/widgets/entry_list_item_content.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _rows = 20;

class _CountingDao extends LibraryEntriesDao {
  _CountingDao(super.db);

  int singleWatches = 0;
  int allWatches = 0;

  @override
  Stream<LibraryEntryWithSeries?> watchEntryWithSeries(String seriesId) {
    singleWatches++;
    return super.watchEntryWithSeries(seriesId);
  }

  @override
  Stream<List<LibraryEntryWithSeries>> watchAllEntriesWithSeries() {
    allWatches++;
    return super.watchAllEntriesWithSeries();
  }
}

class _CountingDatabase extends AppDatabase {
  _CountingDatabase() : super.forTesting(NativeDatabase.memory());

  late final _counting = _CountingDao(this);

  @override
  _CountingDao get libraryEntriesDao => _counting;
}

class _LoggedInAuth extends ChangeNotifier implements ProfileAuthService {
  @override
  bool get isLoggedIn => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

String _id(int i) => 's$i';

Future<void> _seed(AppDatabase db, int i) async {
  await db
      .into(db.seriesTable)
      .insert(
        SeriesTableCompanion.insert(
          id: _id(i),
          title: 'Series $i',
          coverUrl: '',
          description: '',
        ),
      );
  await db
      .into(db.libraryEntriesTable)
      .insert(
        LibraryEntriesTableCompanion.insert(
          id: 'entry-$i',
          seriesId: _id(i),
          state: 'reading',
          progressChapter: const Value(1),
        ),
      );
}

Future<void> _setChapter(AppDatabase db, int i, int chapter) =>
    (db.update(db.libraryEntriesTable)..where((t) => t.seriesId.equals(_id(i))))
        .write(LibraryEntriesTableCompanion(progressChapter: Value(chapter)));

Series _series(int i) => Series.fromJson({
  'id': _id(i),
  'title': 'Series $i',
  'state': 'active',
  'content_rating': 'safe',
});

void main() {
  late _CountingDatabase db;
  late SeriesListDeps deps;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
    await LocalizationService().init();
    db = _CountingDatabase();
    deps = SeriesListDeps(
      auth: _LoggedInAuth(),
      library: LibraryService(auth: _LoggedInAuth(), database: db),
      prefetch: (_) {},
    );
  });

  tearDown(() async {
    debugOnRebuildDirtyWidget = null;
    await db.close();
    SettingsManager.resetForTesting();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(Duration.zero);
    }
  }

  Future<void> pumpRows(WidgetTester tester, {int count = _rows}) async {
    tester.view.physicalSize = const Size(430, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              for (var i = 0; i < count; i++)
                EntryListItem(
                  series: _series(i),
                  deps: deps,
                  listStyle: AppListStyle.compact,
                ),
            ],
          ),
        ),
      ),
    );
    await settle(tester);
  }

  // Drift closes a watch on a zero timer, which must fire before the test body ends.
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  }

  LibraryEntry? entryAt(WidgetTester tester, int i) => tester
      .widgetList<EntryListItemContent>(find.byType(EntryListItemContent))
      .elementAt(i)
      .entry;

  testWidgets(
    'rows share one library watch and only the changed row rebuilds',
    (tester) async {
      await tester.runAsync(() async {
        for (var i = 0; i < _rows; i++) {
          await _seed(db, i);
        }
      });
      await pumpRows(tester);

      final dao = db.libraryEntriesDao;
      expect(dao.singleWatches + dao.allWatches, 1);

      var rebuilds = 0;
      debugOnRebuildDirtyWidget = (element, builtOnce) {
        if (element.widget is StreamBuilder<LibraryEntry?>) rebuilds++;
      };
      await tester.runAsync(() => _setChapter(db, 3, 9));
      await settle(tester);
      debugOnRebuildDirtyWidget = null;

      expect(entryAt(tester, 3)?.progressChapter, 9);
      expect(entryAt(tester, 4)?.progressChapter, 1);
      expect(rebuilds, 1);
      await unmount(tester);
    },
  );

  testWidgets('a row follows its entry being added and removed', (
    tester,
  ) async {
    await tester.runAsync(() => _seed(db, 0));
    await pumpRows(tester, count: 2);
    expect(entryAt(tester, 0)?.state, 'reading');
    expect(entryAt(tester, 1), isNull);

    // One transaction: a second write would queue behind the fake-zone requery.
    await tester.runAsync(
      () => db.transaction(() async {
        await _seed(db, 1);
        await (db.delete(
          db.libraryEntriesTable,
        )..where((t) => t.seriesId.equals(_id(0)))).go();
      }),
    );
    await settle(tester);

    expect(entryAt(tester, 0), isNull);
    expect(entryAt(tester, 1)?.state, 'reading');
    await unmount(tester);
  });
}
