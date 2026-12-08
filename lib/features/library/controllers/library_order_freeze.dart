import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/models/library_sync_status.dart';

/// Holds rows where the user last saw them, so an entry they just edited does not slide out from
/// under the next tap. A new sort context, a finished sync or [thaw] sorts afresh.
class LibraryOrderFreeze extends ChangeNotifier {
  final ValueListenable<LibrarySyncStatus>? _sync;
  bool _wasSyncing;

  Map<String, int>? _rank;
  Object? _context;
  int _revision = 0;

  /// Changes whenever a held order is let go, so a cached result built on it is stale.
  int get revision => _revision;

  LibraryOrderFreeze({ValueListenable<LibrarySyncStatus>? sync})
    : _sync = sync,
      _wasSyncing = sync?.value.isSyncing ?? false {
    _sync?.addListener(_onSync);
  }

  @override
  void dispose() {
    _sync?.removeListener(_onSync);
    super.dispose();
  }

  void thaw() {
    if (_rank == null) return;
    _rank = null;
    _revision++;
    notifyListeners();
  }

  void _onSync() {
    final syncing = _sync!.value.isSyncing;
    if (_wasSyncing && !syncing) thaw();
    _wasSyncing = syncing;
  }

  /// Entries seen before keep their order; a new one goes before the entry it preceded in [sorted].
  List<LibraryEntry> apply(List<LibraryEntry> sorted, Object context) {
    final rank = _rank;
    if (rank == null || context != _context) return _remember(sorted, context);

    final known = <LibraryEntry>[];
    final before = <String, List<LibraryEntry>>{};
    var pending = <LibraryEntry>[];
    for (final entry in sorted) {
      if (!rank.containsKey(entry.series.id)) {
        pending.add(entry);
        continue;
      }
      known.add(entry);
      if (pending.isNotEmpty) {
        before[entry.series.id] = pending;
        pending = [];
      }
    }
    known.sort((a, b) => rank[a.series.id]!.compareTo(rank[b.series.id]!));
    return _remember([
      for (final entry in known) ...[...?before[entry.series.id], entry],
      ...pending,
    ], context);
  }

  List<LibraryEntry> _remember(List<LibraryEntry> order, Object context) {
    _rank = {for (var i = 0; i < order.length; i++) order[i].series.id: i};
    _context = context;
    return order;
  }
}
