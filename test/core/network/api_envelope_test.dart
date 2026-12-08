import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/network/api_envelope.dart';

void main() {
  group('parseDataList', () {
    test('skips an item whose parser throws instead of failing the page', () {
      final json = {
        'data': [
          {'id': 1},
          {'id': 'bad'},
          {'id': 3},
        ],
      };

      final ids = parseDataList(json, (item) => item['id'] as int);

      expect(ids, [1, 3]);
    });
  });

  group('totalCount', () {
    test('reads a numeric or string total', () {
      expect(totalCount({'total': 12}), 12);
      expect(totalCount({'total': '34'}), 34);
      expect(totalCount({'pagination': {'count': '56'}}), 56);
    });

    test('degrades to zero on an unusable total', () {
      expect(totalCount({'total': 'many'}), 0);
      expect(totalCount({'total': true}), 0);
    });
  });
}
