import 'dart:convert';
import 'dart:typed_data';

/// One protobuf field: its bytes for a length-delimited one, its raw number otherwise.
class ProtoField {
  const ProtoField(this.number, {this.bytes, this.varint, this.fixed32});

  final int number;
  final Uint8List? bytes;
  final int? varint;
  final int? fixed32;

  String get string => utf8.decode(bytes ?? const [], allowMalformed: true);

  /// A repeated number is written one field each, or packed into one.
  List<int> get varints {
    if (varint case final int single) return [single];
    final data = bytes;
    if (data == null) return const [];
    final reader = _Reader(data);
    final out = <int>[];
    while (!reader.isDone) {
      out.add(reader.varint());
    }
    return out;
  }

  double get float {
    final raw = fixed32;
    if (raw == null) return 0;
    final view = ByteData(4)..setUint32(0, raw, Endian.little);
    return view.getFloat32(0, Endian.little);
  }
}

typedef ProtoSpan = ({int number, int start, int end, bool isBytes});

/// Just enough protobuf for a Mihon backup; a handful of fields don't justify a dependency.
abstract final class Proto {
  /// Throws a [FormatException] for bytes that aren't protobuf.
  static List<ProtoField> read(Uint8List data) {
    final reader = _Reader(data);
    final out = <ProtoField>[];
    while (!reader.isDone) {
      out.add(reader.field());
    }
    return out;
  }

  static List<ProtoSpan> spans(Uint8List data) {
    final reader = _Reader(data);
    final out = <ProtoSpan>[];
    while (!reader.isDone) {
      final start = reader.position;
      final field = reader.field();
      out.add((
        number: field.number,
        start: start,
        end: reader.position,
        isBytes: field.bytes != null,
      ));
    }
    return out;
  }
}

class _Reader {
  _Reader(this._data);

  final Uint8List _data;
  int position = 0;

  bool get isDone => position >= _data.length;

  int varint() {
    var result = 0;
    for (var shift = 0; shift < 64; shift += 7) {
      if (isDone) throw const FormatException('cut off varint');
      final byte = _data[position++];
      result |= (byte & 0x7f) << shift;
      if (byte & 0x80 == 0) return result;
    }
    throw const FormatException('bad varint');
  }

  Uint8List _take(int length) {
    final end = position + length;
    if (length < 0 || end > _data.length) {
      throw const FormatException('bad length');
    }
    final bytes = Uint8List.sublistView(_data, position, end);
    position = end;
    return bytes;
  }

  ProtoField field() {
    final tag = varint();
    final number = tag >> 3;
    if (number <= 0) throw const FormatException('bad field number');
    switch (tag & 7) {
      case 0:
        return ProtoField(number, varint: varint());
      case 1:
        _take(8);
        return ProtoField(number);
      case 2:
        return ProtoField(number, bytes: _take(varint()));
      case 5:
        final data = ByteData.sublistView(_take(4));
        return ProtoField(number, fixed32: data.getUint32(0, Endian.little));
    }
    throw const FormatException('unsupported wire type');
  }
}

class ProtoWriter {
  final BytesBuilder _out = BytesBuilder();

  void varint(int number, int value) {
    _varint(number << 3);
    _varint(value);
  }

  void float(int number, double value) {
    _varint(number << 3 | 5);
    final data = ByteData(4)..setFloat32(0, value, Endian.little);
    _out.add(data.buffer.asUint8List());
  }

  void bytes(int number, List<int> value) {
    _varint(number << 3 | 2);
    _varint(value.length);
    _out.add(value);
  }

  void raw(List<int> value) => _out.add(value);

  void string(int number, String value) => bytes(number, utf8.encode(value));

  void _varint(int value) {
    var rest = value;
    while (rest > 0x7f) {
      _out.addByte(rest & 0x7f | 0x80);
      rest >>= 7;
    }
    _out.addByte(rest);
  }

  Uint8List take() => _out.takeBytes();
}
