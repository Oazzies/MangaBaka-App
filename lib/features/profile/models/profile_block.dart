import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/profile/models/profile_block_data.dart';
import 'package:mangabaka_app/features/stacks/models/stack_detail.dart';

part 'profile_block_kinds_part.dart';

/// `invalid` is any block, of any key, whose stored config the server can no longer read.
enum ProfileBlockState {
  ready,
  insufficientData,
  unavailable,
  failed,
  invalid;

  static ProfileBlockState fromJson(Object? value) => switch (value) {
    'ready' => ready,
    'insufficient_data' => insufficientData,
    'failed' => failed,
    'invalid' => invalid,
    _ => unavailable,
  };
}

/// One block of a profile page (`GET /v2/users/{username}/profile`, `GET /v2/my/profile/blocks`).
/// Only a ready block carries data; [config] stays raw so an editor can send it back unchanged.
sealed class ProfileBlock {
  final String id;
  final String key;
  final int version;
  final ProfileBlockState state;
  final String? stateDescription;
  final Map<String, dynamic> config;

  const ProfileBlock({
    required this.id,
    required this.key,
    required this.version,
    required this.state,
    this.stateDescription,
    this.config = const {},
  });

  /// The newest config version of each key this app reads, as the site served them when checked.
  /// A newer one parses as an [UnknownProfileBlock], so its config is never read with old rules.
  static const Map<String, int> knownVersions = {
    'stats_overview': 1,
    'activity_heatmap': 1,
    'activity_feed': 1,
    'library_row': 2,
    'text': 1,
    'stack': 1,
    'split': 1,
  };

  bool get isReady => state == ProfileBlockState.ready;

  /// False for a key or a [version] this app does not know.
  bool get isSupported => this is! UnknownProfileBlock;

  /// The heading the owner typed, if this kind of block takes one.
  String? get title => null;

  /// A block without a `key` is no block at all.
  static ProfileBlock? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final json = raw.cast<String, dynamic>();
    final key = json['key'];
    if (key is! String || key.isEmpty) return null;
    final head = _Head.from(json, key);
    if (head.version > (knownVersions[key] ?? 0)) {
      return UnknownProfileBlock._(head);
    }
    final data = json['data'] is Map
        ? (json['data'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    final c = head.config;
    return switch (key) {
      'stats_overview' => StatsOverviewBlock._(
        head,
        stats: head.ready ? ProfileStats.fromJson(data) : null,
      ),
      'activity_heatmap' => ActivityHeatmapBlock._(
        head,
        days: HeatmapDay.listFrom(data['days']),
      ),
      'activity_feed' => ActivityFeedBlock._(
        head,
        layout: c['layout'] == 'rail'
            ? ActivityFeedLayout.rail
            : ActivityFeedLayout.list,
        limit: _limit(c['limit'], ActivityFeedBlock.defaultLimit, 20),
        cards: ActivityCard.listFrom(data['cards']),
      ),
      'library_row' => LibraryRowBlock._(
        head,
        sortBy: _text(c['sort_by']) ?? 'default',
        description: _text(c['description']),
        limit: _limit(c['limit'], LibraryRowBlock.defaultLimit, 13),
        items: ProfileLibraryItem.listFrom(data['entries']),
        states: [
          if (c['state'] is List)
            for (final s in c['state'] as List)
              if (s is String) s,
        ],
      ),
      'text' => TextBlock._(head, body: _text(c['body']) ?? ''),
      'stack' => StackBlock._(
        head,
        stackId: c['stack_id'] is num ? (c['stack_id'] as num).toInt() : null,
        layout: c['layout'] == 'grid'
            ? StackBlockLayout.grid
            : StackBlockLayout.row,
        numbered: c['numbered'] != false,
        showDescription: c['show_description'] != false,
        stack: ProfileStackInfo.tryParse(data['stack']),
        entries: _stackEntries(data['entries']),
      ),
      'split' => SplitBlock._(head, columns: _columns(data['columns'])),
      _ => UnknownProfileBlock._(head),
    };
  }

  static List<ProfileBlock> listFrom(Object? raw) => [
    if (raw is List)
      for (final b in raw) ?tryParse(b),
  ];

  static List<ProfileBlock?> _columns(Object? raw) => [
    if (raw is List)
      for (final c in raw) tryParse(c),
  ];

  static List<StackEntry> _stackEntries(Object? raw) {
    final out = <StackEntry>[
      if (raw is List)
        for (final e in raw)
          if (e is Map) StackEntry.fromJson(e.cast<String, dynamic>()),
    ];
    return out..sort((a, b) => a.rank.compareTo(b.rank));
  }

  static int _limit(Object? v, int fallback, int max) =>
      v is num ? v.toInt().clamp(1, max) : fallback;

  static String? _text(Object? v) {
    final s = v?.toString().trim();
    return (s == null || s.isEmpty) ? null : s;
  }
}

class _Head {
  final String id;
  final String key;
  final int version;
  final ProfileBlockState state;
  final String? stateDescription;
  final Map<String, dynamic> config;

  const _Head(
    this.id,
    this.key,
    this.version,
    this.state,
    this.stateDescription,
    this.config,
  );

  factory _Head.from(Map<String, dynamic> json, String key) => _Head(
    json['id']?.toString() ?? '',
    key,
    json['version'] is num ? (json['version'] as num).toInt() : 1,
    ProfileBlockState.fromJson(json['state']),
    ProfileBlock._text(json['state_description']),
    json['config'] is Map
        ? (json['config'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{},
  );

  bool get ready => state == ProfileBlockState.ready;

  String? get title => ProfileBlock._text(config['title']);
}
