import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/transfer/services/account_reader.dart';
import 'package:mangabaka_app/features/transfer/services/library_importer.dart';

/// An account that behaves like the batch endpoint and the changes feed: a batch lands whole or not
/// at all, only sent fields change, and `lists` replaces.
class FakeAccount {
  FakeAccount({
    Map<int, Map<String, Object?>> entries = const {},
    this.lists = const {},
  }) {
    entries.forEach((id, e) => this.entries[id] = {..._blank(id), ...e});
    lists = {...lists};
  }

  static const pageSize = 2;

  final Map<int, Map<String, Object?>> entries = {};
  Map<int, String> lists;

  /// Series the server refuses, which sinks the batch they are in.
  final Set<int> refused = {};

  /// Thrown by the next batches, one each.
  final List<Object> batchErrors = [];
  final List<List<int>> batches = [];
  Object? readError;
  Object? listError;
  void Function()? onRead;
  int writes = 0;

  /// The ones made here that nobody else can see.
  final Set<String> privateLists = {};
  int _nextList = 100;

  static Map<String, Object?> _blank(int id) => {
    'series_id': id,
    'state': 'reading',
    'progress_chapter': null,
    'progress_volume': null,
    'rating': null,
    'number_of_rereads': null,
    'start_date': null,
    'finish_date': null,
    'note': null,
    'read_link': null,
    'is_private': false,
    'priority': 20,
    'list_ids': <int>[],
    'created_at': '2025-01-01T00:00:00.000Z',
    'updated_at': '2025-01-01T00:00:00.000Z',
  };

  AccountReader get reader => AccountReader(changes);

  Future<LibraryChangesPage> changes(String? cursor) async {
    if (cursor == null) onRead?.call();
    if (readError case final error?) throw error;
    final from = int.parse(cursor ?? '0');
    final ids = entries.keys.skip(from).take(pageSize);
    final next = from + pageSize;
    return LibraryChangesPage(
      items: [
        if (cursor == null)
          for (final MapEntry(:key, :value) in lists.entries)
            {
              'type': 'list',
              'action': 'create',
              'current': {'id': key, 'name': value},
            },
        for (final id in ids)
          {
            'type': 'entry',
            'action': 'create',
            'current': {...entries[id]!},
          },
      ],
      cursor: '$next',
      more: next < entries.length,
    );
  }

  Future<void> batch(
    List<Map<String, Object?>> sent, {
    required bool insertOnly,
  }) async {
    batches.add([for (final e in sent) e['series_id']! as int]);
    if (batchErrors.isNotEmpty) throw batchErrors.removeAt(0);
    if (sent.any((e) => refused.contains(e['series_id']))) {
      throw ApiException(message: 'refused', statusCode: 400);
    }
    for (final e in sent) {
      final id = e['series_id']! as int;
      if (insertOnly && entries.containsKey(id)) continue;
      writes++;
      entries[id] = {
        ...entries[id] ?? _blank(id),
        for (final MapEntry(:key, :value) in e.entries)
          if (key == 'lists')
            'list_ids': [...value! as List<int>]
          else
            key: value,
        'updated_at': '2026-12-26T00:00:00.000Z',
      };
    }
  }

  AccountActions get actions => AccountActions(
    createList: (name, {required isPrivate}) async {
      if (listError case final error?) throw error;
      lists[_nextList] = name;
      if (isPrivate) privateLists.add(name);
      return _nextList++;
    },
    deleteList: (id) async => lists.remove(id),
    deleteEntries: (ids) async => ids.forEach(entries.remove),
  );
}
