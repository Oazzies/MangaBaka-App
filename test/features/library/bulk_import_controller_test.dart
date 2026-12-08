import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/features/library/import/bulk_import_controller.dart';
import 'package:mangabaka_app/features/library/models/library_batch_add_result.dart';
import 'package:mangabaka_app/features/library/models/library_sync_status.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

Series _series(String id, String title) =>
    Series.fromJson({'id': id, 'title': title, 'state': 'active'});

void main() {
  group('parseTitles', () {
    test('strips list markers, blanks and repeats', () {
      final titles = BulkImportController.parseTitles(
        '1. Frieren\r\n- One Piece\n\n* Berserk\n2) frieren\n  Monster  \n',
      );
      expect(titles, ['Frieren', 'One Piece', 'Berserk', 'Monster']);
    });

    test('caps the list length', () {
      final text = List.generate(500, (i) => 'Title $i').join('\n');
      expect(
        BulkImportController.parseTitles(text),
        hasLength(BulkImportController.maxTitles),
      );
    });
  });

  group('matching and adding', () {
    late List<List<String>> batches;

    BulkImportController build({
      Map<String, List<Series>> matches = const {},
      Set<String> inLibrary = const {},
      Set<String> failing = const {},
      Set<String> onAccount = const {},
      Set<String> rejectedStates = const {},
      ValueNotifier<LibrarySyncStatus>? syncStatus,
    }) {
      batches = [];
      return BulkImportController(
        match: (title) async {
          if (failing.contains(title)) throw Exception('boom');
          return matches[title] ?? const [];
        },
        isInLibrary: (id) async => inLibrary.contains(id),
        addBatch: (ids, state) async {
          batches.add([...ids, state]);
          if (rejectedStates.contains(state)) throw Exception('rejected');
          return LibraryBatchAddResult(
            added: ids.where((id) => !onAccount.contains(id)).toSet(),
            skipped: ids.where(onAccount.contains).toSet(),
          );
        },
        syncStatus: syncStatus,
      );
    }

    test('classifies each line and preselects only what can be added',
        () async {
      final c = build(
        matches: {
          'Frieren': [_series('1', 'Frieren')],
          'Berserk': [_series('2', 'Berserk')],
        },
        inLibrary: {'2'},
        failing: {'Broken'},
      );
      await c.start('Frieren\nBerserk\nNope\nBroken');

      final byQuery = {for (final r in c.rows) r.query: r};
      expect(byQuery['Frieren']!.status, ImportRowStatus.matched);
      expect(byQuery['Frieren']!.selected, isTrue);
      expect(byQuery['Berserk']!.status, ImportRowStatus.inLibrary);
      expect(byQuery['Berserk']!.selected, isFalse);
      expect(byQuery['Nope']!.status, ImportRowStatus.notFound);
      expect(byQuery['Broken']!.status, ImportRowStatus.failed);
      expect(c.selectedCount, 1);
      expect(c.isMatching, isFalse);
    });

    test('two titles matching the same series add it once', () async {
      final c = build(matches: {
        'Frieren': [_series('1', 'Frieren')],
        'Sousou no Frieren': [_series('1', 'Frieren')],
      });
      await c.start('Frieren\nSousou no Frieren');
      c.setTargetState('reading');

      final created = (await c.addSelected()).added.length;

      expect(created, 1);
      expect(batches, [
        ['1', 'reading'],
      ]);
    });

    test('a restarted match leaves progress and flags to the new run',
        () async {
      final c = build(matches: {
        'A': [_series('1', 'A')],
        'B': [_series('2', 'B')],
      });
      final first = c.start('A\nB');
      await c.start('A');
      await first;

      expect(c.rows, hasLength(1));
      expect(c.progress, 1.0);
      expect(c.isMatching, isFalse);
    });

    test('adds only the selected rows, in the chosen state', () async {
      final c = build(matches: {
        'A': [_series('1', 'A')],
        'B': [_series('2', 'B')],
      });
      await c.start('A\nB');
      c.setTargetState('reading');
      c.toggle(c.rows[1]);

      final created = (await c.addSelected()).added.length;

      expect(created, 1);
      expect(batches, [
        ['1', 'reading'],
      ]);
    });

    test('a row whose source named a state is added in that state', () async {
      final c = build(matches: {
        'A': [_series('1', 'A')],
        'B': [_series('2', 'B')],
        'C': [_series('3', 'C')],
      });
      await c.start('title,status\nA,Completed\nB,\nC,Dropped');
      c.setTargetState('reading');

      final created = (await c.addSelected()).added.length;

      expect(created, 3);
      // B named no state, so it takes the one chosen for the import.
      expect(batches, [
        ['1', 'completed'],
        ['2', 'reading'],
        ['3', 'dropped'],
      ]);
    });

    test('ignoring the file statuses puts every row in the chosen state',
        () async {
      final c = build(matches: {
        'A': [_series('1', 'A')],
        'B': [_series('2', 'B')],
      });
      await c.start('title,status\nA,Completed\nB,Dropped', useStates: false);
      c.setTargetState('paused');

      await c.addSelected();

      expect(batches, [
        ['1', '2', 'paused'],
      ]);
    });

    test('reset returns to the input step', () async {
      final c = build(matches: {
        'A': [_series('1', 'A')],
      });
      await c.start('A');
      expect(c.hasRows, isTrue);

      c.reset();

      expect(c.hasRows, isFalse);
      expect(c.isMatching, isFalse);
    });

    test('choosing another candidate re-checks the library', () async {
      final c = build(
        matches: {
          'A': [_series('1', 'A'), _series('9', 'A2')],
        },
        inLibrary: {'9'},
      );
      await c.start('A');

      await c.choose(c.rows.single, 1);

      expect(c.rows.single.match!.id, '9');
      expect(c.rows.single.status, ImportRowStatus.inLibrary);
      expect(c.rows.single.selected, isFalse);
    });

    test('a series already on the account ends up marked as in it', () async {
      final c = build(
        matches: {
          'A': [_series('1', 'A')],
          'B': [_series('2', 'B')],
        },
        onAccount: {'2'},
      );
      await c.start('A\nB');

      final result = await c.addSelected();

      expect(result.added, {'1'});
      expect(result.skipped, {'2'});
      expect(
        c.rows.map((r) => r.status),
        everyElement(ImportRowStatus.inLibrary),
      );
      expect(c.selectedCount, 0);
    });

    test('a failed batch keeps what the others added', () async {
      final c = build(
        matches: {
          'A': [_series('1', 'A')],
          'B': [_series('2', 'B')],
        },
        rejectedStates: {'dropped'},
      );
      await c.start('title,status\nA,Completed\nB,Dropped');

      final result = await c.addSelected();

      expect(result.added, {'1'});
      expect(result.failed, {'2'});
      expect(c.rows[0].status, ImportRowStatus.inLibrary);
      expect(c.rows[1].selected, isTrue);
    });

    test('when every batch fails the error reaches the caller', () async {
      final c = build(
        matches: {
          'A': [_series('1', 'A')],
        },
        rejectedStates: {'plan_to_read'},
      );
      await c.start('A');

      await expectLater(c.addSelected(), throwsException);
      expect(c.isAdding, isFalse);
    });

    test('nothing is added while the library syncs', () async {
      final sync = ValueNotifier(const LibrarySyncStatus(isSyncing: true));
      final c = build(
        matches: {
          'A': [_series('1', 'A')],
        },
        syncStatus: sync,
      );
      await c.start('A');

      expect(c.canAdd, isFalse);
      expect((await c.addSelected()).isEmpty, isTrue);
      expect(batches, isEmpty);

      var notified = false;
      c.addListener(() => notified = true);
      sync.value = const LibrarySyncStatus();
      expect(notified, isTrue);
      expect(c.canAdd, isTrue);
      c.dispose();
      sync.dispose();
    });
  });
}
