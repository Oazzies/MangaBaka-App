import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/library/models/entry_edit.dart';
import 'package:mangabaka_app/features/library/services/edits/completing_edits.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
  });
  tearDown(SettingsManager.resetForTesting);

  LibraryEntryWithSeries held({int? chapter, int? volume, String? status}) =>
      LibraryEntryWithSeries(
        libraryEntry: LibraryEntriesTableData(
          id: 'e',
          state: 'reading',
          seriesId: '42',
          progressChapter: chapter,
          progressVolume: volume,
        ),
        series: SeriesTableData(
          id: '42',
          title: 't',
          coverUrl: '',
          description: '',
          status: status,
          totalChapters: '20',
          finalVolume: '4',
          secondaryTitles: '[]',
          authors: '[]',
          artists: '[]',
          links: '[]',
          publishers: '[]',
          genres: '[]',
          tags: '[]',
        ),
      );

  test('a status alone carries no progress', () {
    expect(stateEdit(held(), 'paused'), {EntryEdit.state: 'paused'});
    expect(stateEdit(null, 'completed'), {EntryEdit.state: 'completed'});
  });

  test('completing takes along what was asked and is still open', () {
    expect(
      stateEdit(
        held(chapter: 3, volume: 4),
        'completed',
        completeChapters: true,
        completeVolumes: true,
      ),
      {EntryEdit.state: 'completed', EntryEdit.chapter: 20},
    );
  });

  test('progress never goes below nothing', () {
    expect(progressEdit(held(), chapter: -1), {EntryEdit.chapter: 0});
  });

  test('the last chapter completes a finished series when asked to', () async {
    final finished = held(chapter: 19, volume: 3, status: 'completed');
    expect(progressEdit(finished, chapter: 20), {EntryEdit.chapter: 20});

    await SettingsManager().setAutoCompleteSeriesStatus(
      AutoCompleteProgressMode.always,
    );
    expect(progressEdit(finished, chapter: 20), {
      EntryEdit.state: 'completed',
      EntryEdit.chapter: 20,
      EntryEdit.volume: 4,
    });
    expect(progressEdit(finished, chapter: 19), {EntryEdit.chapter: 19});
  });
}
