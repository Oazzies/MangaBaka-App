import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_skeleton.dart';
import 'package:mangabaka_app/features/home/models/upcoming_data.dart';
import 'package:mangabaka_app/features/home/models/upcoming_release.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_cover.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';
import 'package:mangabaka_app/features/series/utils/series_labels.dart';

/// One volume: the row opens its series, each format its own volume page.
class UpcomingReleaseRow extends StatelessWidget {
  final UpcomingData data;
  final UpcomingRelease release;
  final VoidCallback onOpenSeries;
  final ValueChanged<SeriesWork> onOpenWork;

  const UpcomingReleaseRow({
    super.key,
    required this.data,
    required this.release,
    required this.onOpenSeries,
    required this.onOpenWork,
  });

  static const double _pad = 10;
  static const double _coverWidth = 62;
  static const double _titleSize = 14;
  static const double _metaSize = 12.5;
  static const double _formatSize = 11.5;
  static const double _line = 1.25;

  /// Text lines are laid out in whole pixels.
  static double _lineHeight(BuildContext context, double fontSize) =>
      (MediaQuery.textScalerOf(context).scale(fontSize) * _line).ceilToDouble();

  static double _formatHeight(BuildContext context) =>
      _lineHeight(context, _formatSize) + 16;

  /// Every row is this tall, so a day's place in the list is known without building it.
  static double heightOf(BuildContext context) {
    final text =
        _lineHeight(context, _titleSize) * 2 +
        3 +
        _lineHeight(context, _metaSize) +
        8 +
        _formatHeight(context);
    return math.max(_coverWidth * 1.5, text) + _pad * 2;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final work = release.work;
    final volume = work.sequenceString.isEmpty
        ? ''
        : '${LocalizationService().translate('abbr_volume')} '
              '${work.sequenceString}';
    final rest = [
      if (work.edition != _standardEdition) work.edition,
      work.publisher,
    ].where((s) => s.isNotEmpty).join(' · ');

    final inLibrary = data.isInLibrary(work);

    return MbTappable(
      pressedScale: 0.985,
      onTap: onOpenSeries,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          _RowCard(
            child: Row(
              children: [
                UpcomingCover(
                  data: data,
                  work: work,
                  width: _coverWidth,
                  radius: 10,
                  markLibrary: false,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: EdgeInsets.only(right: inLibrary ? 20 : 0),
                        child: Text(
                          data.titleOf(work),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.sans(
                            color: c.text,
                            fontSize: _titleSize,
                            fontWeight: FontWeight.w600,
                            height: _line,
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: volume,
                              style: TextStyle(
                                color: c.accent,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (volume.isNotEmpty && rest.isNotEmpty)
                              const TextSpan(text: ' · '),
                            TextSpan(text: rest),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.sans(
                          color: c.textMuted,
                          fontSize: _metaSize,
                          height: _line,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: _formatHeight(context),
                        child: Row(
                          children: [
                            for (final (i, w) in release.works.indexed) ...[
                              if (i > 0) const SizedBox(width: 6),
                              Flexible(
                                child: _FormatChip(
                                  work: w,
                                  onTap: () => onOpenWork(w),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (inLibrary)
            const Positioned(top: 8, right: 8, child: UpcomingLibraryMark()),
        ],
      ),
    );
  }

  static const String _standardEdition = 'Standard Edition';
}

class _RowCard extends StatelessWidget {
  final Widget child;

  const _RowCard({required this.child});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(UpcomingReleaseRow._pad),
    decoration: BoxDecoration(
      color: context.colors.surface,
      borderRadius: BorderRadius.circular(AppConstants.cardRadius),
    ),
    child: child,
  );
}

class UpcomingReleaseRowSkeleton extends StatelessWidget {
  const UpcomingReleaseRowSkeleton({super.key});

  @override
  Widget build(BuildContext context) => _RowCard(
    child: Row(
      children: [
        const MbSkeleton(
          width: UpcomingReleaseRow._coverWidth,
          height: UpcomingReleaseRow._coverWidth * 1.5,
          radius: 10,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MbSkeleton.line(
                context,
                fontSize: UpcomingReleaseRow._titleSize,
                widthFactor: 0.8,
              ),
              const SizedBox(height: 3),
              MbSkeleton.line(
                context,
                fontSize: UpcomingReleaseRow._metaSize,
                widthFactor: 0.5,
              ),
              const SizedBox(height: 8),
              MbSkeleton(
                width: 92,
                height: UpcomingReleaseRow._formatHeight(context),
                radius: AppConstants.pillRadius,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _FormatChip extends StatelessWidget {
  final SeriesWork work;
  final VoidCallback onTap;

  const _FormatChip({required this.work, required this.onTap});

  /// "$14.99" from the API's "14.99 USD"; whatever does not parse is shown as it came.
  static String _price(String raw) {
    final parts = raw.split(' ');
    final value = double.tryParse(parts.first);
    if (value == null || parts.length != 2) return raw;
    return NumberFormat.simpleCurrency(
      locale: 'en_US',
      name: parts.last,
    ).format(value);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final price = work.priceString;
    final format = SeriesLabels.medium(work.medium);
    return MbTappable(
      pressedScale: 0.95,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: c.surfaceRaised,
          borderRadius: BorderRadius.circular(AppConstants.pillRadius),
        ),
        child: Center(
          widthFactor: 1,
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: format.isEmpty
                      ? LocalizationService().translate('upcoming_volume')
                      : format,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (price != null)
                  TextSpan(
                    text: '  ${_price(price)}',
                    style: TextStyle(color: c.textMuted),
                  ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.sans(
              color: c.text,
              fontSize: UpcomingReleaseRow._formatSize,
              height: UpcomingReleaseRow._line,
            ),
          ),
        ),
      ),
    );
  }
}
