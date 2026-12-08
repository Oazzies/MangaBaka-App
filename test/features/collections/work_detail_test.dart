import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/collections/models/edition.dart';
import 'package:mangabaka_app/features/collections/models/work_detail.dart';

import '../../support/work_fixtures.dart';

void main() {
  group('WorkDetail.fromJson', () {
    test('reads every field the full work carries', () {
      final w = WorkDetail.fromJson(WorkFixtures.fullJson());

      expect(w.id, WorkFixtures.fullId);
      expect(w.seriesId, '1002');
      expect(w.seriesTitle, 'The Apothecary Diaries');
      expect(w.seriesContentRating, 'safe');
      expect(w.sequence, '1');
      expect(w.subTitle, 'The Rumour in the Rear Palace');
      expect(w.releaseDate, '2024-02-07');
      expect(w.pages, 176);
      expect(w.coverUrl, 'https://cdn.example/x250.jpg');
      expect(w.coverRating, 'safe');
      expect(w.identifiers.single.name, 'isbn-13');
      expect(w.identifiers.single.value, '978-6-075-78567-7');
      expect(w.prices, ['12.99 USD', '1200 JPY']);
      expect(w.trimMm, (127.0, 180.98));
      expect(w.chapters, '1,2,3,4');
      expect(w.note, 'Multiple covers');
      expect(w.partOfVolume, isEmpty);
      expect(w.revision, isEmpty);
      expect(w.description, startsWith('Maomao'));
      expect(w.links.single.url, startsWith('https://tiendapanini.com.mx/'));
      expect(w.links.single.language, 'es-la');
      expect(w.collections, hasLength(2));
      expect(w.collections.first.publisherName, 'Panini Manga México');
      expect(w.collections.first.publisherId, '246');
      expect(w.collectionTitle, 'Los Diarios de la Boticaria');
    });

    test('lists each edition once across collections', () {
      final w = WorkDetail.fromJson(WorkFixtures.fullJson());
      expect(w.editions.map((e) => e.id), [WorkFixtures.editionId]);
      expect(w.editions.single.language, 'English (English)');
    });

    test('a sparse work leaves everything empty instead of failing', () {
      final w = WorkDetail.fromJson(WorkFixtures.sparseJson());

      expect(w.subTitle, isEmpty);
      expect(w.releaseDate, isEmpty);
      expect(w.pages, isNull);
      expect(w.coverUrl, isNull);
      expect(w.identifiers, isEmpty);
      expect(w.prices, isEmpty);
      expect(w.trimMm, isNull);
      expect(w.chapters, isEmpty);
      expect(w.note, isEmpty);
      expect(w.description, isEmpty);
      expect(w.links, isEmpty);
      expect(w.collections, isEmpty);
      expect(w.editions, isEmpty);
      expect(w.collectionTitle, 'The Apothecary Diaries');
    });

    test('a trim with one side missing is dropped', () {
      final json = WorkFixtures.fullJson()
        ..['trim'] = {'w_mm': 127, 'h_mm': null};
      expect(WorkDetail.fromJson(json).trimMm, isNull);
    });
  });

  group('Edition.fromJson', () {
    test('reads the language name and override text', () {
      final e = Edition.fromJson({
        ...WorkFixtures.editionJson(),
        'override_text': 'Deluxe',
      });
      expect(e.name, 'Standard Edition');
      expect(e.language, 'English (English)');
      expect(e.overrideText, 'Deluxe');
    });

    test('the list shape without a language still parses', () {
      final e = Edition.fromJson({'id': 'x', 'name': 'Omnibus Edition'});
      expect(e.language, isEmpty);
      expect(e.description, isEmpty);
    });
  });
}
