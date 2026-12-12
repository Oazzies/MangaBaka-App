part of 'profile_block.dart';

sealed class _TitledBlock extends ProfileBlock {
  @override
  final String? title;

  _TitledBlock(_Head h)
    : title = h.title,
      super(
        id: h.id,
        key: h.key,
        version: h.version,
        state: h.state,
        stateDescription: h.stateDescription,
        config: h.config,
      );
}

class StatsOverviewBlock extends _TitledBlock {
  final ProfileStats? stats;

  StatsOverviewBlock._(super.h, {this.stats});
}

class ActivityHeatmapBlock extends _TitledBlock {
  final List<HeatmapDay> days;

  ActivityHeatmapBlock._(super.h, {this.days = const []});
}

enum ActivityFeedLayout { list, rail }

class ActivityFeedBlock extends _TitledBlock {
  static const int defaultLimit = 16;

  final ActivityFeedLayout layout;
  final int limit;
  final List<ActivityCard> cards;

  ActivityFeedBlock._(
    super.h, {
    required this.layout,
    required this.limit,
    this.cards = const [],
  });

  List<ActivityCard> get shown => cards.take(limit).toList();
}

class LibraryRowBlock extends _TitledBlock {
  static const int defaultLimit = 13;

  /// One of the spec's `sort_by` values; it also names the row when [title] is empty.
  final String sortBy;
  final String? description;
  final int limit;
  final List<ProfileLibraryItem> items;

  /// The owner's reading states the row is limited to; empty for every state.
  final List<String> states;

  LibraryRowBlock._(
    super.h, {
    required this.sortBy,
    this.description,
    required this.limit,
    this.items = const [],
    this.states = const [],
  });

  List<ProfileLibraryItem> get shown => items.take(limit).toList();
}

class TextBlock extends _TitledBlock {
  /// Markdown, the same as the bio.
  final String body;

  TextBlock._(super.h, {required this.body});
}

enum StackBlockLayout { row, grid }

class StackBlock extends _TitledBlock {
  final int? stackId;
  final StackBlockLayout layout;
  final bool numbered;
  final bool showDescription;
  final ProfileStackInfo? stack;
  final List<StackEntry> entries;

  StackBlock._(
    super.h, {
    this.stackId,
    required this.layout,
    required this.numbered,
    required this.showDescription,
    this.stack,
    this.entries = const [],
  });

  /// Left out, the heading is the stack's own title.
  String? get heading => title ?? stack?.title;

  Iterable<StackEntry> get liveEntries =>
      entries.where((e) => !e.isPlaceholder);
}

/// Two columns, left then right; a column is null when empty or not shown to this viewer.
class SplitBlock extends _TitledBlock {
  final List<ProfileBlock?> columns;

  SplitBlock._(super.h, {this.columns = const []});
}

/// A key this app does not know yet: skipped when ready, explained when not.
class UnknownProfileBlock extends _TitledBlock {
  UnknownProfileBlock._(super.h);
}
