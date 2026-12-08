import 'package:flutter/foundation.dart' show immutable;

/// The subset of the `GET /v2/my/library` filters the app can reproduce exactly from its local ones.
@immutable
class LibraryBulkFilter {
  final List<String> type;
  final List<String> typeNot;
  final List<String> status;
  final List<String> statusNot;
  final List<String> contentRating;
  final List<String> notContentRating;
  final List<String> state;
  final List<int> lists;

  const LibraryBulkFilter({
    this.type = const [],
    this.typeNot = const [],
    this.status = const [],
    this.statusNot = const [],
    this.contentRating = const [],
    this.notContentRating = const [],
    this.state = const [],
    this.lists = const [],
  });

  Map<String, List<String>> get _params => {
    'type': type,
    'type_not': typeNot,
    'status': status,
    'status_not': statusNot,
    'content_rating': contentRating,
    'not_content_rating': notContentRating,
    'state': state,
    'list': [for (final id in lists) '$id'],
  };

  Map<String, List<String>> toJson() => {
    for (final e in _params.entries)
      if (e.value.isNotEmpty) e.key: e.value,
  };

  String get _key =>
      toJson().entries.map((e) => '${e.key}=${e.value.join(',')}').join('&');

  @override
  bool operator ==(Object other) =>
      other is LibraryBulkFilter && other._key == _key;

  @override
  int get hashCode => _key.hashCode;
}

class LibraryBulkSummary {
  final int matched;

  /// Series of the matched set on each list; lists holding none are left out.
  final Map<int, int> lists;

  const LibraryBulkSummary({required this.matched, required this.lists});
}
