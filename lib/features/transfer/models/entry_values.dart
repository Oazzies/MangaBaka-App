import 'package:flutter/foundation.dart';

/// What a library entry records about a series, under the API's own names.
enum EntryField {
  state('state'),
  chapter('progress_chapter'),
  volume('progress_volume'),
  rating('rating'),
  rereads('number_of_rereads'),
  startDate('start_date'),
  finishDate('finish_date'),
  note('note'),
  readLink('read_link'),
  isPrivate('is_private'),
  priority('priority');

  const EntryField(this.apiName);

  final String apiName;
}

/// An absent field means nothing is recorded, so 0, blank and null are never stored: the API reads
/// them the same way, and a comparison must not see them as different.
@immutable
class EntryValues {
  const EntryValues._(this._values);

  static const EntryValues empty = EntryValues._({});

  static const states = {
    'plan_to_read',
    'reading',
    'completed',
    'paused',
    'dropped',
    'rereading',
    'considering',
  };

  static const int defaultPriority = 20;

  final Map<EntryField, Object> _values;

  factory EntryValues(Map<EntryField, Object?> raw) => EntryValues._({
    for (final field in EntryField.values)
      if (clean(field, raw[field]) case final Object value) field: value,
  });

  factory EntryValues.fromApi(Map<dynamic, dynamic> json) =>
      EntryValues({for (final f in EntryField.values) f: json[f.apiName]});

  Object? operator [](EntryField field) => _values[field];

  String? get state => _values[EntryField.state] as String?;
  num? get chapter => _values[EntryField.chapter] as num?;
  num? get volume => _values[EntryField.volume] as num?;
  int? get rating => _values[EntryField.rating] as int?;
  int? get rereads => _values[EntryField.rereads] as int?;
  String? get startDate => _values[EntryField.startDate] as String?;
  String? get finishDate => _values[EntryField.finishDate] as String?;
  String? get note => _values[EntryField.note] as String?;
  String? get readLink => _values[EntryField.readLink] as String?;
  bool get isPrivate => _values[EntryField.isPrivate] as bool? ?? false;
  int get priority => _values[EntryField.priority] as int? ?? defaultPriority;

  Iterable<EntryField> get fields => _values.keys;
  bool get isEmpty => _values.isEmpty;

  /// Without what a new entry gets by itself.
  Iterable<EntryField> get toldFields => fields.where(
    (field) => switch (field) {
      EntryField.isPrivate => isPrivate,
      EntryField.priority => priority != defaultPriority,
      _ => true,
    },
  );

  EntryValues withField(EntryField field, Object? value) =>
      EntryValues({..._values, field: value});

  /// With [only], a named field that holds nothing is sent as null, which clears it.
  Map<String, Object?> toApi({Iterable<EntryField>? only}) => {
    for (final field in only ?? _values.keys)
      field.apiName:
          _values[field] ??
          switch (field) {
            EntryField.isPrivate => false,
            EntryField.priority => defaultPriority,
            _ => null,
          },
  };

  /// Null for anything that isn't a value the API would accept for [field].
  static Object? clean(EntryField field, Object? raw) => switch (field) {
    EntryField.state => states.contains(raw) ? raw : null,
    EntryField.chapter || EntryField.volume => _progress(raw),
    EntryField.rating => _count(raw, max: 100),
    EntryField.rereads => _count(raw, max: 1000),
    EntryField.startDate || EntryField.finishDate => _day(raw),
    EntryField.note => _text(raw),
    EntryField.readLink => _link(raw),
    EntryField.isPrivate => raw is bool ? raw : null,
    EntryField.priority => _priority(raw),
  };

  static num? number(Object? raw) => switch (raw) {
    final num n when n.isFinite => n,
    final String s => num.tryParse(s.trim()),
    _ => null,
  };

  static num? _progress(Object? raw) {
    final n = number(raw);
    if (n == null || !n.isFinite || n <= 0 || n > 10000) return null;
    return n == n.roundToDouble() ? n.toInt() : n;
  }

  static int? _count(Object? raw, {required int max}) {
    final n = number(raw);
    if (n == null || !n.isFinite) return null;
    final rounded = n.round();
    return rounded <= 0 || rounded > max ? null : rounded;
  }

  static int? _priority(Object? raw) {
    final n = number(raw)?.round();
    return n == null || n < 10 || n > 30 ? null : n;
  }

  static String? _text(Object? raw) =>
      raw is String && raw.trim().isNotEmpty ? raw : null;

  static const _unsafeSchemes = {'', 'javascript', 'data', 'vbscript', 'file'};

  static String? _link(Object? raw) {
    final text = _text(raw)?.trim();
    final uri = text == null ? null : Uri.tryParse(text);
    return uri == null || _unsafeSchemes.contains(uri.scheme) ? null : text;
  }

  static final _dayPattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})(?:$|[T ])');

  static String? _day(Object? raw) {
    if (raw is! String) return null;
    final m = _dayPattern.firstMatch(raw.trim());
    if (m == null) return null;
    final [year, month, day] = [
      for (var i = 1; i <= 3; i++) int.parse(m.group(i)!),
    ];
    if (year < 1679 || year > 2262) return null;
    final date = DateTime.utc(year, month, day);
    if (date.month != month || date.day != day) return null;
    return '${m.group(1)}-${m.group(2)}-${m.group(3)}';
  }

  @override
  bool operator ==(Object other) =>
      other is EntryValues && mapEquals(other._values, _values);

  @override
  int get hashCode => Object.hashAllUnordered(
    _values.entries.map((e) => Object.hash(e.key, e.value)),
  );

  @override
  String toString() =>
      'EntryValues(${toApi().entries.map((e) => '${e.key}: ${e.value}').join(', ')})';
}
