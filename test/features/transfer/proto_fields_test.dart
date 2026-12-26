import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/transfer/services/readers/proto_fields.dart';

void main() {
  test('what is written reads back', () {
    final data =
        (ProtoWriter()
              ..varint(1, 300)
              ..float(6, 12.5)
              ..string(100, 'Frieren'))
            .take();
    final [number, float, text] = Proto.read(data);
    expect((number.number, number.varint), (1, 300));
    expect((float.number, float.float), (6, 12.5));
    expect((text.number, text.string), (100, 'Frieren'));
  });

  test('a repeated number is read packed or not', () {
    final packed = (ProtoWriter()..bytes(17, [1, 2, 0xac, 0x02])).take();
    expect(Proto.read(packed).single.varints, [1, 2, 300]);
    expect(const ProtoField(17, varint: 4).varints, [4]);
  });

  test('spans cover every byte', () {
    final data =
        (ProtoWriter()
              ..string(1, 'a')
              ..varint(2, 5)
              ..string(3, 'bc'))
            .take();
    final spans = Proto.spans(data);
    expect(spans.first.start, 0);
    expect(spans.last.end, data.length);
    for (var i = 1; i < spans.length; i++) {
      expect(spans[i].start, spans[i - 1].end);
    }
  });

  test('cut off data throws', () {
    final data = (ProtoWriter()..string(1, 'Frieren')).take();
    expect(
      () => Proto.read(Uint8List.sublistView(data, 0, data.length - 2)),
      throwsFormatException,
    );
  });
}
