enum ConfigFieldKind {
  text,
  markdown,
  choice,
  integer,
  boolean,
  multiChoice,
  freeList,

  /// A shape this version cannot edit: shown as it is and sent back untouched.
  unknown,
}

typedef FieldProblem = ({String key, Map<String, String> args});

class ConfigField {
  final String name;
  final ConfigFieldKind kind;
  final bool required;
  final bool nullable;
  final int? maxLength;
  final RegExp? pattern;
  final int? min;
  final int? max;
  final List<String> options;
  final int? maxItems;
  final bool integerItems;
  final Object? defaultValue;

  const ConfigField({
    required this.name,
    required this.kind,
    this.required = false,
    this.nullable = false,
    this.maxLength,
    this.pattern,
    this.min,
    this.max,
    this.options = const [],
    this.maxItems,
    this.integerItems = false,
    this.defaultValue,
  });

  factory ConfigField.fromJson(
    String name,
    Map schema, {
    bool required = false,
  }) {
    final types = _types(schema['type']);
    final nullable = types.contains('null');
    final type = types.where((t) => t != 'null').firstOrNull;
    final items = schema['items'] is Map ? schema['items'] as Map : const {};
    final itemTypes = _types(items['type']);
    final itemEnum = _strings(items['enum']);
    final maxLength = _int(schema['maxLength']);
    final description = schema['description']?.toString() ?? '';
    final kind = switch (type) {
      'string' when _strings(schema['enum']).isNotEmpty =>
        ConfigFieldKind.choice,
      'string'
          when description.contains('Markdown') || (maxLength ?? 0) > 1000 =>
        ConfigFieldKind.markdown,
      'string' => ConfigFieldKind.text,
      'integer' || 'number' => ConfigFieldKind.integer,
      'boolean' => ConfigFieldKind.boolean,
      'array' when schema['prefixItems'] != null => ConfigFieldKind.unknown,
      'array' when itemTypes.contains('string') && itemEnum.isNotEmpty =>
        ConfigFieldKind.multiChoice,
      'array'
          when itemTypes.contains('string') || itemTypes.contains('integer') =>
        ConfigFieldKind.freeList,
      _ => ConfigFieldKind.unknown,
    };
    final bounds = kind == ConfigFieldKind.freeList ? items : schema;
    return ConfigField(
      name: name,
      kind: kind,
      required: required,
      nullable: nullable,
      maxLength: maxLength,
      pattern: _pattern(bounds['pattern']),
      min:
          _int(bounds['minimum']) ??
          switch (_int(bounds['exclusiveMinimum'])) {
            final n? => n + 1,
            null => null,
          },
      max: _int(bounds['maximum']),
      options: kind == ConfigFieldKind.multiChoice
          ? itemEnum
          : _strings(schema['enum']),
      maxItems: _int(schema['maxItems']),
      integerItems: itemTypes.contains('integer'),
      defaultValue: schema['default'],
    );
  }

  bool get editable => kind != ConfigFieldKind.unknown;

  Object? get initialValue =>
      defaultValue ??
      switch (kind) {
        ConfigFieldKind.choice => options.firstOrNull,
        ConfigFieldKind.boolean => false,
        ConfigFieldKind.text || ConfigFieldKind.markdown => '',
        ConfigFieldKind.multiChoice || ConfigFieldKind.freeList => <Object>[],
        _ => null,
      };

  FieldProblem? problem(Map<String, dynamic> config) {
    if (!editable) return null;
    final present = config.containsKey(name);
    final value = config[name];
    if (!present || value == null) {
      if (!required || (present && nullable)) return null;
      return (key: 'profile_edit_field_required', args: const {});
    }
    switch (kind) {
      case ConfigFieldKind.text || ConfigFieldKind.markdown:
        final text = value.toString();
        if (maxLength != null && text.length > maxLength!) {
          return (
            key: 'profile_edit_field_too_long',
            args: {'{n}': '$maxLength'},
          );
        }
        if (pattern != null && !pattern!.hasMatch(text)) {
          return (key: 'profile_edit_field_required', args: const {});
        }
      case ConfigFieldKind.choice:
        if (!options.contains(value)) return _invalid;
      case ConfigFieldKind.integer:
        if (value is! num || value != value.roundToDouble()) return _invalid;
        if (!_inRange(value.toInt())) return _range;
      case ConfigFieldKind.boolean:
        if (value is! bool) return _invalid;
      case ConfigFieldKind.multiChoice || ConfigFieldKind.freeList:
        if (value is! List) return _invalid;
        if (maxItems != null && value.length > maxItems!) {
          return (
            key: 'profile_edit_field_too_many',
            args: {'{n}': '$maxItems'},
          );
        }
        for (final item in value) {
          if (!_itemOk(item)) return _invalid;
        }
      case ConfigFieldKind.unknown:
        break;
    }
    return null;
  }

  bool _itemOk(Object? item) {
    if (kind == ConfigFieldKind.multiChoice) return options.contains(item);
    if (integerItems) return item is int && _inRange(item);
    return item is String && (pattern == null || pattern!.hasMatch(item));
  }

  bool _inRange(int n) =>
      (min == null || n >= min!) && (max == null || n <= max!);

  FieldProblem get _invalid =>
      (key: 'profile_edit_field_invalid', args: const {});

  FieldProblem get _range => (
    key: 'profile_edit_field_range',
    args: {'{min}': '${min ?? ''}', '{max}': '${max ?? ''}'},
  );

  static List<String> _types(Object? type) => switch (type) {
    final String t => [t],
    final List l => [for (final t in l) t.toString()],
    _ => const [],
  };

  static List<String> _strings(Object? list) => list is List
      ? [
          for (final v in list)
            if (v is String) v,
        ]
      : const [];

  static int? _int(Object? v) => v is num ? v.toInt() : null;

  static RegExp? _pattern(Object? p) {
    if (p is! String) return null;
    try {
      return RegExp(p);
    } on FormatException {
      return null;
    }
  }
}

class BlockConfigSchema {
  final List<ConfigField> fields;

  const BlockConfigSchema(this.fields);

  static final Expando<BlockConfigSchema> _parsed = Expando();

  /// Parsed once per catalog schema: rows and checks ask on every rebuild.
  static BlockConfigSchema of(Map<String, dynamic> schema) =>
      _parsed[schema] ??= BlockConfigSchema.fromJson(schema);

  bool get editable => fields.any((f) => f.editable);

  factory BlockConfigSchema.fromJson(Map<String, dynamic> schema) {
    final props = schema['properties'];
    final required = ConfigField._strings(schema['required']).toSet();
    return BlockConfigSchema([
      if (props is Map)
        for (final MapEntry(:key, :value) in props.entries)
          if (value is Map)
            ConfigField.fromJson(
              key.toString(),
              value,
              required: required.contains(key),
            ),
    ]);
  }

  Map<String, dynamic> initialConfig() => {
    for (final f in fields)
      if (f.required) f.name: f.initialValue,
  };

  Map<String, FieldProblem> problems(Map<String, dynamic> config) => {
    for (final f in fields) f.name: ?f.problem(config),
  };

  /// An emptied optional field is left out, so the server falls back to its default.
  static Map<String, dynamic> withValue(
    Map<String, dynamic> config,
    ConfigField field,
    Object? value,
  ) {
    final next = Map<String, dynamic>.of(config);
    final empty =
        value == null ||
        (value is String && value.isEmpty) ||
        (value is List && value.isEmpty);
    if (empty && !field.required) {
      next.remove(field.name);
    } else if (value == null && !field.nullable) {
      next[field.name] = field.initialValue;
    } else {
      next[field.name] = value;
    }
    return next;
  }
}
