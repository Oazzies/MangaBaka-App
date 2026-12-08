/// One change `POST /v2/my/library/bulk` applies to every targeted series.
sealed class LibraryBulkChange {
  const LibraryBulkChange();

  Map<String, Object> toJson();
}

/// The changes the API accepts with a filter target. Removal is not one of them.
sealed class FilterableBulkChange extends LibraryBulkChange {
  const FilterableBulkChange();
}

final class BulkSetState extends FilterableBulkChange {
  final String state;
  final bool fillChapters;
  final bool fillVolumes;

  const BulkSetState(
    this.state, {
    this.fillChapters = false,
    this.fillVolumes = false,
  });

  @override
  Map<String, Object> toJson() => {
    'action': 'set_state',
    'state': state,
    if (state == 'completed' && (fillChapters || fillVolumes))
      'set_progress': {'chapter': fillChapters, 'volume': fillVolumes},
  };
}

final class BulkUpdateLists extends FilterableBulkChange {
  final List<int> add;
  final List<int> remove;

  const BulkUpdateLists({this.add = const [], this.remove = const []});

  @override
  Map<String, Object> toJson() => {
    'action': 'update_lists',
    'add': add,
    'remove': remove,
  };
}

final class BulkSetVisibility extends FilterableBulkChange {
  final bool isPrivate;

  const BulkSetVisibility({required this.isPrivate});

  @override
  Map<String, Object> toJson() => {
    'action': 'set_visibility',
    'is_private': isPrivate,
  };
}

final class BulkDelete extends LibraryBulkChange {
  const BulkDelete();

  @override
  Map<String, Object> toJson() => {'action': 'delete'};
}
