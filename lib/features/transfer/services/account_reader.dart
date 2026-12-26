import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/transfer/models/account_snapshot.dart';

typedef ChangesFetcher = Future<LibraryChangesPage> Function(String? cursor);

/// Reads the complete library from the account. It returns all of it or throws: a backup or a
/// comparison built on half a library would be worse than none.
class AccountReader {
  AccountReader(this._fetch);

  final ChangesFetcher _fetch;

  Future<AccountSnapshot> read() async {
    final entries = <int, AccountEntry>{};
    final lists = <int, String>{};
    String? cursor;
    while (true) {
      final page = await _fetch(cursor);
      if (page.rejected) {
        throw ParseException(message: 'The library feed refused its cursor');
      }
      for (final item in page.items) {
        _apply(item, entries, lists);
      }
      if (!page.more) break;
      if (page.cursor == null || page.cursor == cursor) {
        throw ParseException(message: 'The library feed stopped halfway');
      }
      cursor = page.cursor;
    }
    return AccountSnapshot(entries: entries, lists: lists);
  }

  static void _apply(
    Map<String, dynamic> item,
    Map<int, AccountEntry> entries,
    Map<int, String> lists,
  ) {
    final current = item['current'];
    final type = item['type'];
    if (type != 'entry' && type != 'list') return;
    if (current is! Map) {
      throw ParseException(message: 'A library $type had no content');
    }
    final isDelete = item['action'] == 'delete';
    try {
      if (type == 'entry') {
        if (isDelete) {
          entries.remove((current['series_id'] as num).toInt());
        } else {
          final entry = AccountEntry.fromJson(current);
          entries[entry.seriesId] = entry;
        }
      } else {
        final id = (current['id'] as num).toInt();
        isDelete ? lists.remove(id) : lists[id] = current['name'] as String;
      }
    } on FormatException catch (e, st) {
      throw _unreadable(type as String, e, st);
    } on TypeError catch (e, st) {
      throw _unreadable(type as String, e, st);
    }
  }

  static ParseException _unreadable(String type, Object e, StackTrace st) =>
      ParseException(
        message: 'A library $type could not be read',
        originalError: e,
        stackTrace: st,
      );
}
