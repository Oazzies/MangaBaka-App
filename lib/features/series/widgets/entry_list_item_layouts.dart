import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/series/widgets/entry_progress_overlay.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

class EntryListLayoutHelper {
  static Widget buildCoverImage({
    required Series series,
    required String? heroTagPrefix,
    required double width,
    double? height,
    BorderRadiusGeometry borderRadius = const BorderRadius.all(
      Radius.circular(12),
    ),
  }) {
    final cover = ListenableBuilder(
      listenable: SettingsManager(),
      builder: (context, _) {
        final isBlurred = SettingsManager().blurredContentRatings.contains(
          series.contentRating.toLowerCase(),
        );
        return ClipRRect(
          borderRadius: borderRadius,
          child: WidgetUtils.networkImage(
            url: series.coverUrl,
            width: width,
            height: height ?? double.infinity,
            fit: BoxFit.cover,
            memCacheWidth: 300,
            blurred: isBlurred,
          ),
        );
      },
    );

    // Cover flight into series detail, disabled for now.
    // final heroTag = heroTagPrefix != null
    //     ? '${heroTagPrefix}_${series.id}'
    //     : 'series_cover_${series.id}';
    // return Hero(tag: heroTag, child: cover);
    return cover;
  }

  static Widget buildPlaceholder(double width, double? height) {
    return Builder(
      builder: (context) => Container(
        width: width,
        height: height ?? double.infinity,
        color: context.colors.surfaceRaised,
        child: Icon(
          Icons.broken_image_rounded,
          color: context.colors.textMuted,
          size: width > 50 ? 40 : 24,
        ),
      ),
    );
  }

  static Widget buildTopOverlays({
    required BuildContext context,
    required bool combineBadges,
    required Series series,
    required LibraryEntry? entry,
    required int? progressOverride,
    required SettingsManager settings,
    required LocalizationService l10n,
    required LibraryService library,
  }) {
    return EntryProgressOverlay(
      series: series,
      entry: entry,
      combineBadges: combineBadges,
      progressOverride: progressOverride,
      settings: settings,
      l10n: l10n,
      library: library,
    );
  }
}

ShapeBorder _gridCardShape(BuildContext context, bool hovered) {
  return RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(8),
    side: BorderSide(
      color: hovered ? context.colors.accent : Colors.transparent,
      width: 2,
    ),
  );
}

class CoverOnlyGridItem extends StatelessWidget {
  final Series series;
  final String? heroTagPrefix;
  final LibraryEntry? entry;
  final int? progressOverride;
  final bool hovered;
  final LibraryService library;

  const CoverOnlyGridItem({
    super.key,
    required this.series,
    required this.library,
    this.heroTagPrefix,
    this.entry,
    this.progressOverride,
    this.hovered = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: context.colors.surface,
      clipBehavior: Clip.antiAlias,
      shape: _gridCardShape(context, hovered),
      child: DerivedLayoutBuilder<bool>(
        derive: (constraints) =>
            constraints.maxWidth < EntryProgressOverlay.combineBelowWidth,
        builder: (context, combineBadges) {
          final l10n = LocalizationService();
          final settings = SettingsManager();

          return Stack(
            fit: StackFit.expand,
            children: [
              EntryListLayoutHelper.buildCoverImage(
                series: series,
                heroTagPrefix: heroTagPrefix,
                width: double.infinity,
                borderRadius: BorderRadius.zero,
              ),
              EntryListLayoutHelper.buildTopOverlays(
                context: context,
                combineBadges: combineBadges,
                series: series,
                entry: entry,
                progressOverride: progressOverride,
                settings: settings,
                l10n: l10n,
                library: library,
              ),
            ],
          );
        },
      ),
    );
  }
}

class CompactGridItem extends StatelessWidget {
  final Series series;
  final String? heroTagPrefix;
  final String displayTitle;
  final LibraryEntry? entry;
  final int? progressOverride;
  final bool hovered;
  final LibraryService library;

  const CompactGridItem({
    super.key,
    required this.series,
    required this.library,
    this.heroTagPrefix,
    required this.displayTitle,
    this.entry,
    this.progressOverride,
    this.hovered = false,
  });

  @override
  Widget build(BuildContext context) {
    final settings = SettingsManager();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 0.65,
          child: Card(
            color: context.colors.surface,
            clipBehavior: Clip.antiAlias,
            shape: _gridCardShape(context, hovered),
            margin: EdgeInsets.zero,
            child: DerivedLayoutBuilder<bool>(
              derive: (constraints) =>
                  constraints.maxWidth < EntryProgressOverlay.combineBelowWidth,
              builder: (context, combineBadges) {
                final l10n = LocalizationService();

                return Stack(
                  fit: StackFit.expand,
                  children: [
                    EntryListLayoutHelper.buildCoverImage(
                      series: series,
                      heroTagPrefix: heroTagPrefix,
                      width: double.infinity,
                      borderRadius: BorderRadius.zero,
                    ),
                    EntryListLayoutHelper.buildTopOverlays(
                      context: context,
                      combineBadges: combineBadges,
                      series: series,
                      entry: entry,
                      progressOverride: progressOverride,
                      settings: settings,
                      l10n: l10n,
                      library: library,
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
            child: Text(
              displayTitle,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: hovered ? context.colors.accent : context.colors.text,
                fontSize: 12,
              ),
              maxLines: settings.compactGridTitleRows,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ],
    );
  }
}
