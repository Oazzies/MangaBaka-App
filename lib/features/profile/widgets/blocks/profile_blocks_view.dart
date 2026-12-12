import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:mangabaka_app/features/profile/models/profile_block.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_block_rails.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_content_blocks.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_heatmap_block.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_split_block.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_stack_block.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_stats_block.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_unready_block.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_bio_image.dart';
import 'package:mangabaka_app/features/profile/widgets/header/tap_to_load_image.dart';

/// How blocks render on this page. [own]: your own page, where blocks visitors do not see yet
/// show why; [onOpenActivity] opens the page owner's full activity.
class ProfileBlockOptions {
  final ProfileBlockRails rails;
  final bool own;
  final VoidCallback? onOpenActivity;

  const ProfileBlockOptions({
    this.rails = const PhoneProfileBlockRails(),
    this.own = false,
    this.onOpenActivity,
  });

  /// Images in markdown the page owner wrote: loaded on tap unless the page is yours.
  MarkdownImageBuilder get imageBuilder =>
      own ? ProfileBioImage.builder : TapToLoadImage.builder;
}

/// A profile's blocks in page order. A key this app does not know, or a block with nothing in it,
/// is left out; a block that is not ready is left out unless the page is your own.
class ProfileBlocksView extends StatelessWidget {
  final List<ProfileBlock> blocks;
  final ProfileBlockOptions options;

  const ProfileBlocksView({
    super.key,
    required this.blocks,
    this.options = const ProfileBlockOptions(),
  });

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final b in blocks)
        if (ProfileBlockView.shows(b, own: options.own)) b,
    ];
    final keys = ProfileBlockView.keysFor(shown);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, block) in shown.indexed) ...[
          if (i > 0) SizedBox(height: options.rails.blockGap),
          ProfileBlockView(key: keys[i], block: block, options: options),
        ],
      ],
    );
  }
}

class ProfileBlockView extends StatelessWidget {
  final ProfileBlock block;
  final ProfileBlockOptions options;

  const ProfileBlockView({
    super.key,
    required this.block,
    required this.options,
  });

  /// By id, so a block appearing or leaving above does not remount the ones below; by position
  /// only for a block without an id or with one already taken.
  static List<Key> keysFor(List<ProfileBlock?> blocks) {
    final taken = <String>{};
    return [
      for (final (i, b) in blocks.indexed)
        b != null && b.id.isNotEmpty && taken.add(b.id)
            ? ValueKey('id:${b.id}')
            : ValueKey('at:$i'),
    ];
  }

  static bool shows(ProfileBlock block, {required bool own}) {
    if (!block.isSupported) return own;
    if (!block.isReady) return own && block.stateDescription != null;
    return switch (block) {
      StatsOverviewBlock(:final stats) => stats != null,
      ActivityHeatmapBlock() => true,
      ActivityFeedBlock(:final cards) => cards.isNotEmpty,
      LibraryRowBlock(:final items) => items.isNotEmpty,
      TextBlock(:final title, :final body) => title != null || body.isNotEmpty,
      StackBlock(:final stack, :final liveEntries) =>
        stack != null && liveEntries.isNotEmpty,
      SplitBlock(:final columns) => columns.any(
        (c) => c != null && shows(c, own: own),
      ),
      UnknownProfileBlock() => own,
    };
  }

  @override
  Widget build(BuildContext context) {
    final block = this.block;
    if (!block.isSupported || !block.isReady) {
      return ProfileUnreadyBlock(block: block, options: options);
    }
    return switch (block) {
      StatsOverviewBlock(:final stats?) => ProfileStatsBlock(
        stats: stats,
        options: options,
      ),
      ActivityHeatmapBlock() => ProfileHeatmapBlock(
        block: block,
        options: options,
      ),
      ActivityFeedBlock() => ProfileActivityBlock(
        block: block,
        options: options,
      ),
      LibraryRowBlock() => ProfileLibraryRowBlock(
        block: block,
        options: options,
      ),
      TextBlock() => ProfileTextBlock(block: block, options: options),
      StackBlock() => ProfileStackBlock(block: block, options: options),
      SplitBlock() => ProfileSplitBlock(block: block, options: options),
      _ => const SizedBox.shrink(),
    };
  }
}
