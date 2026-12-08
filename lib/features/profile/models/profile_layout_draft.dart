import 'dart:math';

import 'package:mangabaka_app/features/profile/models/block_config_schema.dart';
import 'package:mangabaka_app/features/profile/models/my_profile_blocks.dart';
import 'package:mangabaka_app/features/profile/models/profile_block.dart';
import 'package:mangabaka_app/features/profile/models/profile_edit_rules.dart';

/// One entry of the layout as `PATCH /v2/my/profile` takes it, kept as raw JSON so whatever this
/// version does not understand goes back exactly as it was read.
class LayoutItem {
  static const String splitKey = 'split';
  static const int columnCount = 2;

  final Map<String, dynamic> json;

  const LayoutItem(this.json);

  String get id => json['id']?.toString() ?? '';
  String? get key => json['key'] is String ? json['key'] as String : null;

  /// `{id, keep: true}`: a stored block the server can no longer read, kept as it is.
  bool get kept => json['keep'] == true;
  int get version =>
      json['version'] is num ? (json['version'] as num).toInt() : 1;
  bool get isSplit => key == splitKey;

  Map<String, dynamic> get config => json['config'] is Map
      ? (json['config'] as Map).cast<String, dynamic>()
      : const {};

  /// Left, then right; `null` is an empty column.
  List<LayoutItem?> get columns {
    final raw = config['columns'];
    return [
      for (var i = 0; i < columnCount; i++)
        if (raw is List && i < raw.length && raw[i] is Map)
          LayoutItem((raw[i] as Map).cast<String, dynamic>())
        else
          null,
    ];
  }

  /// The renderer reads a newer config with old rules nowhere, so the editor writes one nowhere.
  static bool supports(ProfileBlockType type) =>
      type.version <= (ProfileBlock.knownVersions[type.key] ?? 0);

  /// The catalog entry this item can be edited with: same key and same config version.
  ProfileBlockType? typeIn(List<ProfileBlockType> catalog) {
    if (kept) return null;
    return catalog
        .where((t) => t.key == key && t.version == version && supports(t))
        .firstOrNull;
  }

  /// A split of a version this app can't read keeps its columns exactly as they are.
  bool columnsEditableIn(List<ProfileBlockType> catalog) =>
      isSplit && typeIn(catalog) != null;

  LayoutItem withConfig(Map<String, dynamic> config) =>
      LayoutItem({...json, 'config': config});

  LayoutItem withColumn(int column, LayoutItem? item) {
    final cols = [for (final c in columns) c?.json];
    cols[column] = item?.json;
    return withConfig({...config, 'columns': cols});
  }

  static LayoutItem create(ProfileBlockType type, {String? id}) => LayoutItem({
    'id': id ?? ProfileLayoutDraft.newBlockId(),
    'key': type.key,
    'version': type.version,
    'config': type.key == splitKey
        ? {'columns': List<Object?>.filled(columnCount, null)}
        : BlockConfigSchema.fromJson(type.configSchema).initialConfig(),
  });
}

/// Where a problem is: a top-level block, or a column of a split block.
typedef LayoutProblem = ({
  int index,
  int? column,
  String field,
  FieldProblem problem,
});

class ProfileLayoutDraft {
  List<Map<String, dynamic>> _original;
  final List<LayoutItem> _items;

  ProfileLayoutDraft(List<Map<String, dynamic>> layout)
    : _original = [for (final b in layout) _copy(b) as Map<String, dynamic>],
      _items = [
        for (final b in layout) LayoutItem(_copy(b) as Map<String, dynamic>),
      ];

  List<LayoutItem> get items => List.unmodifiable(_items);

  bool get full => _items.length >= ProfileEditRules.layoutMax;

  bool get changed => !_jsonEquals(toJson(), _original);

  /// [sent] is what the server now holds; edits made since stay unsaved.
  void markSaved([List<Map<String, dynamic>>? sent]) => _original = [
    for (final b in sent ?? toJson()) _copy(b) as Map<String, dynamic>,
  ];

  static bool sameJson(Object? a, Object? b) => _jsonEquals(a, b);

  bool add(ProfileBlockType type) {
    if (full) return false;
    _items.add(LayoutItem.create(type));
    return true;
  }

  void removeAt(int index) => _items.removeAt(index);

  /// [to] is the final position of the moved block.
  void move(int from, int to) {
    if (from == to) return;
    _items.insert(to, _items.removeAt(from));
  }

  void setConfig(int index, Map<String, dynamic> config, {int? column}) {
    final item = _items[index];
    if (column == null) {
      _items[index] = item.withConfig(config);
      return;
    }
    final inner = item.columns[column];
    if (inner == null) return;
    _items[index] = item.withColumn(column, inner.withConfig(config));
  }

  /// A new block of [type] in the column, or an empty column for null.
  void setColumn(int index, int column, ProfileBlockType? type) {
    _items[index] = _items[index].withColumn(
      column,
      type == null ? null : LayoutItem.create(type),
    );
  }

  List<Map<String, dynamic>> toJson() => [for (final i in _items) i.json];

  /// Only new and edited blocks: one the server already holds is not this app's to reject.
  List<LayoutProblem> problems(List<ProfileBlockType> catalog) {
    final stored = <String, Object?>{
      for (final b in _original.map(LayoutItem.new)) ...{
        b.id: b.json,
        if (b.isSplit)
          for (final inner in b.columns.nonNulls) inner.id: inner.json,
      },
    };
    final out = <LayoutProblem>[];
    void check(LayoutItem item, int index, int? column) {
      final type = item.typeIn(catalog);
      if (type == null || item.isSplit) return;
      if (_jsonEquals(stored[item.id], item.json)) return;
      final schema = BlockConfigSchema.fromJson(type.configSchema);
      for (final MapEntry(:key, :value)
          in schema.problems(item.config).entries) {
        out.add((index: index, column: column, field: key, problem: value));
      }
    }

    for (final (i, item) in _items.indexed) {
      check(item, i, null);
      if (!item.columnsEditableIn(catalog)) continue;
      for (final (c, inner) in item.columns.indexed) {
        if (inner != null) check(inner, i, c);
      }
    }
    return out;
  }

  static final Random _random = Random.secure();

  /// A random (v4) UUID, the id format the layout requires.
  static String newBlockId() {
    final b = List<int>.generate(16, (_) => _random.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final hex = [for (final v in b) v.toRadixString(16).padLeft(2, '0')].join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  static Object? _copy(Object? v) => switch (v) {
    final Map m => <String, dynamic>{
      for (final e in m.entries) e.key.toString(): _copy(e.value),
    },
    final List l => [for (final e in l) _copy(e)],
    _ => v,
  };

  static bool _jsonEquals(Object? a, Object? b) {
    if (a is Map && b is Map) {
      return a.length == b.length &&
          a.keys.every((k) => b.containsKey(k) && _jsonEquals(a[k], b[k]));
    }
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (!_jsonEquals(a[i], b[i])) return false;
      }
      return true;
    }
    return a == b;
  }
}
