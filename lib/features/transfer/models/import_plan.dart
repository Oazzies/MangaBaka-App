import 'package:mangabaka_app/features/transfer/models/account_snapshot.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_record.dart';

/// A change the user agreed to, still in terms of what they saw on the review.
class ImportChange {
  const ImportChange({
    required this.seriesId,
    required this.title,
    required this.values,
    this.lists = const [],
    this.basis,
  });

  final int seriesId;
  final String title;
  final EntryValues values;

  /// Names of the lists to put it on.
  final List<String> lists;

  /// The library entry the review compared with; null for a series that wasn't there.
  final AccountEntry? basis;

  bool get isNew => basis == null;
}

class ImportPlan {
  const ImportPlan(
    this.changes, {
    this.replaceLists = false,
    this.publicLists = const {},
  });

  final List<ImportChange> changes;

  /// Takes a series that goes on a list off every list the import doesn't name.
  final bool replaceLists;

  /// Keys of new lists the user made public. Any other new list is private: no file says whether
  /// it was, and showing one that was hidden can't be taken back.
  final Set<String> publicLists;

  int get added => changes.where((c) => c.isNew).length;
  int get changed => changes.length - added;
}

enum ImportStep { backingUp, writing, checking }

class ImportOutcome {
  const ImportOutcome({
    required this.backupId,
    this.added = const [],
    this.changed = const [],
    this.failed = const [],
    this.movedOn = const [],
    this.isVerified = true,
    this.error,
  });

  final String backupId;
  final List<PlannedWrite> added;
  final List<PlannedWrite> changed;
  final List<PlannedWrite> failed;

  /// Changed on the account after the review, so left alone.
  final List<ImportChange> movedOn;

  /// False when the result could not be read back, so the counts are what was sent.
  final bool isVerified;
  final Object? error;

  int get succeeded => added.length + changed.length;
}

class UndoOutcome {
  const UndoOutcome({
    this.removed = 0,
    this.restored = 0,
    this.kept = 0,
    this.failed = 0,
  });

  final int removed;
  final int restored;

  /// Changed again since the import, so left as they are now.
  final int kept;
  final int failed;
}
