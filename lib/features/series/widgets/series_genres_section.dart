import 'package:mangabaka_app/features/series/widgets/series_filter_scope.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/metadata_service.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/series/widgets/chip.dart';
import 'package:mangabaka_app/features/series/widgets/series_section_header.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

class SeriesGenresSection extends StatelessWidget {
  final Series series;
  final LocalizationService l10n;
  final MetadataService metadata;

  const SeriesGenresSection({
    super.key,
    required this.series,
    required this.l10n,
    required this.metadata,
  });

  @override
  Widget build(BuildContext context) {
    if (series.genres.isEmpty) return const SizedBox.shrink();
    final detailState = SeriesDetailScreen.of(context);
    final filters = SeriesFilterScope.filtersOf(context);
    final isSelecting = filters != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SeriesSectionHeader(title: l10n.translate('genres')),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < series.genres.length; i++)
              Builder(
                builder: (context) {
                  final genre = series.genres[i];
                  final isSelected =
                      filters?.genre.contains(genre) ?? false;
                  return ChipBase(
                    label: Text(
                      metadata.getGenreLabel(genre),
                      style: AppTypography.sans(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        height: 1.2,
                        color: isSelected
                            ? context.colors.onAccent
                            : context.colors.text,
                      ),
                    ),
                    borderRadius: AppConstants.pillRadius,
                    backgroundColor: isSelected
                        ? context.colors.accent
                        : context.colors.surface,
                    borderColor: isSelected
                        ? context.colors.accent
                        : context.colors.border,
                    onTap: () {
                      if (isSelecting) {
                        detailState?.handleGenreLongPress(genre);
                      } else {
                        detailState?.handleGenreTap(genre);
                      }
                    },
                    onLongPress: () => detailState?.handleGenreLongPress(genre),
                    onSecondaryTap: () =>
                        detailState?.handleGenreLongPress(genre),
                    tooltip: DesktopLayout.isActive(context)
                        ? LocalizationService().translate(
                            'filter_right_click_hint',
                          )
                        : null,
                  );
                },
              ),
          ],
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
