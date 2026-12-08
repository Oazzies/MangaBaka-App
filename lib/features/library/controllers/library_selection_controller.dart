import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_change.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_filter.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_result.dart';
import 'package:mangabaka_app/features/library/services/library_bulk_api.dart';
import 'package:mangabaka_app/features/library/services/library_bulk_service.dart';

/// What the owner shows right now: its series, and the server filter that matches them, if any.
typedef LibrarySelectionScope = ({LibraryBulkFilter? filter, List<String> ids});

typedef _Matching = ({LibraryBulkFilter filter, int count, Set<String> ids});

/// Selected series and the bulk changes on them, shared by every library surface.
class LibrarySelectionController extends ChangeNotifier {
  static final _logger = LoggingService.logger;

  final LibraryBulkService? bulk;
  final LibrarySelectionScope Function()? scopeOf;

  /// Local per-list counts of a set, null while unknown: a second check that the server
  /// counted the same series, since equal totals can hide offsetting differences.
  final Map<int, int>? Function(List<String> seriesIds)? listCountsOf;

  LibrarySelectionController({this.bulk, this.scopeOf, this.listCountsOf});

  final Set<String> _selected = {};
  bool _active = false;
  bool _busy = false;
  bool _disposed = false;

  LibrarySelectionScope? _counted;
  LibraryBulkSummary? _summary;
  int? _offer;
  int _generation = 0;
  _Matching? _matching;

  bool get isSelecting => _active || _selected.isNotEmpty;
  Set<String> get selected => Set.unmodifiable(_selected);
  int get count => _selected.length;
  bool get busy => _busy;
  bool get canBulk => bulk != null;

  /// True while the selection is exactly the set "Select all" picked, so a filter target fits.
  bool get isAllMatching {
    final m = _matching;
    return m != null &&
        m.ids.length == _selected.length &&
        _selected.containsAll(m.ids);
  }

  /// The server's count for everything shown, offered only when it equals the local count.
  int? get selectAllCount {
    final offer = _offer;
    final counted = _counted;
    if (offer == null || counted == null || !isSelecting) return null;
    if (_selected.containsAll(counted.ids)) return null;
    return offer;
  }

  void begin() {
    if (_active) return;
    _entering(() => _active = true);
  }

  void toggle(String seriesId) {
    if (_busy) return;
    _entering(() {
      if (!_selected.remove(seriesId)) _selected.add(seriesId);
    });
  }

  void selectAll(Iterable<String> seriesIds) {
    if (_busy) return;
    _entering(() => _selected.addAll(seriesIds));
  }

  /// Exactly the series shown, by id; works where no server filter matches the view.
  void selectAllShown() => selectAll(scopeOf?.call().ids ?? const []);

  void _entering(VoidCallback change) {
    final was = isSelecting;
    change();
    if (!was && isSelecting) _recount();
    if (!isSelecting) _reset();
    _notify();
  }

  void clear() {
    if (_busy || !isSelecting) return;
    _selected.clear();
    _reset();
    _notify();
  }

  void _reset() {
    _active = false;
    _matching = null;
    _offer = null;
    _summary = null;
    _counted = null;
    _generation++;
  }

  /// Drops series that are gone, such as after a sync removed them from the library.
  void retain(Set<String> present) {
    if (_keepOnly(present)) _notify();
  }

  /// What is shown changed: the selection keeps only series still shown, so a change never
  /// lands on rows the user cannot see, and any select-all snapshot is dropped.
  void scopeChanged() {
    if (!isSelecting) return;
    final now = scopeOf?.call();
    if (_sameScope(now, _counted)) return;
    _matching = null;
    if (now != null) _keepOnly(now.ids.toSet());
    if (isSelecting) _recount();
    _notify();
  }

  /// Whether anything was dropped. A selection emptied this way ends.
  bool _keepOnly(Set<String> keep) {
    final before = _selected.length;
    _selected.removeWhere((id) => !keep.contains(id));
    if (_selected.length == before) return false;
    if (_selected.isEmpty) _reset();
    return true;
  }

  void selectAllMatching() {
    final offer = _offer;
    final counted = _counted;
    final filter = counted?.filter;
    if (_busy || offer == null || counted == null || filter == null) return;
    if (!_sameScope(scopeOf?.call(), counted)) {
      _recount();
      _notify();
      return;
    }
    _selected
      ..clear()
      ..addAll(counted.ids);
    _matching = (filter: filter, count: offer, ids: counted.ids.toSet());
    _notify();
  }

  /// Null when nothing was sent. Success clears the selection; a partial failure keeps the
  /// failed series selected; a 409 keeps it all and recounts.
  Future<LibraryBulkResult?> apply(LibraryBulkChange change) async {
    final bulk = this.bulk;
    if (bulk == null || _busy || _selected.isEmpty) return null;
    final matching = _matching;
    final useFilter = change is FilterableBulkChange && isAllMatching;
    _busy = true;
    _notify();
    try {
      final result = useFilter
          ? await bulk.applyToFilter(matching!.filter, matching.count, change)
          : await bulk.applyToIds(_selected.toList(), change);
      if (_disposed) return result;
      if (result.allSucceeded) {
        _selected.clear();
        _reset();
      } else if (!result.noneSucceeded) {
        _selected
          ..clear()
          ..addAll(result.failedIds);
        _matching = null;
      }
      if (result.conflict) {
        _matching = null;
        if (isSelecting) _recount();
      }
      return result;
    } finally {
      _busy = false;
      _notify();
    }
  }

  /// The owner's list memberships changed or loaded; the last count is judged again.
  void listsChanged() {
    if (_summary == null) return;
    final before = _offer;
    _judge();
    if (_offer != before) _notify();
  }

  void _judge() {
    final summary = _summary;
    final counted = _counted;
    final same =
        summary != null &&
        counted != null &&
        summary.matched == counted.ids.length &&
        mapEquals(summary.lists, listCountsOf?.call(counted.ids));
    _offer = same ? summary.matched : null;
  }

  void _recount() {
    final generation = ++_generation;
    _offer = null;
    _summary = null;
    final scope = _counted = scopeOf?.call();
    final filter = scope?.filter;
    final bulk = this.bulk;
    if (bulk == null || scope == null || filter == null) return;
    final shown = scope.ids.length;
    if (shown == 0 || shown > LibraryBulkApi.maxFiltered) return;
    bulk
        .summary(filter)
        .then(
          (summary) {
            if (_disposed || generation != _generation) return;
            _summary = summary;
            _judge();
            _notify();
          },
          onError: (Object e, StackTrace st) {
            _logger.warning('Library: bulk count failed', e, st);
          },
        );
  }

  static bool _sameScope(LibrarySelectionScope? a, LibrarySelectionScope? b) {
    if (a == null || b == null) return a == b;
    return a.filter == b.filter &&
        a.ids.length == b.ids.length &&
        setEquals(a.ids.toSet(), b.ids.toSet());
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
