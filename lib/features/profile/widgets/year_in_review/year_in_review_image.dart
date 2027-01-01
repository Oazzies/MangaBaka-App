import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/features/profile/models/year_in_review.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

/// The picture others get to see: one fixed size, whatever the screen or the text size.
class YearInReviewImage extends StatelessWidget {
  static const Size size = Size(360, 640);
  static const double _margin = 24;
  static const double _width = 360 - 2 * _margin;

  final YearInReview review;

  /// What of [review] others may see.
  final YearHighlights shown;
  final String username;
  final String Function(String genre) genreLabel;

  const YearInReviewImage({
    super.key,
    required this.review,
    required this.shown,
    required this.username,
    required this.genreLabel,
  });

  static const ImageProvider logo = AssetImage('assets/mangabaka512.png');

  static ImageProvider coverOf(Series series) =>
      WidgetUtils.imageProvider(series.coverUrl, memCacheWidth: 512);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = LocalizationService();
    final covers = [for (final s in shown.rated) s.series];
    return MediaQuery.withNoTextScaling(
      child: Container(
        width: size.width,
        height: size.height,
        color: c.background,
        padding: const EdgeInsets.all(_margin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _brand(context),
            const SizedBox(height: 14),
            Text(
              '${review.year}',
              style: AppTypography.display(
                color: c.accent,
                fontSize: 88,
                height: 1,
              ),
            ),
            _line(
              l10n
                  .translate('year_in_review')
                  .replaceAll('{year}', '')
                  .trim()
                  .toUpperCase(),
              AppTypography.display(color: c.text, fontSize: 26),
            ),
            const Spacer(),
            _totals(context, l10n, large: covers.isEmpty),
            if (shown.genres.isNotEmpty) ...[const Spacer(), _genres(context)],
            if (covers.isNotEmpty) ...[const Spacer(), _Covers(covers)],
          ],
        ),
      ),
    );
  }

  Widget _brand(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        const Image(image: logo, width: 28, height: 28),
        const SizedBox(width: 8),
        Text(
          AppConstants.appName.toUpperCase(),
          style: AppTypography.display(color: c.text, fontSize: 14),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            username.isEmpty ? '' : '@$username',
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.sans(
              color: c.textMuted,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  /// Large and below each other where no covers fill the picture.
  Widget _totals(
    BuildContext context,
    LocalizationService l10n, {
    required bool large,
  }) {
    final c = context.colors;
    final figures = [
      for (final (label, value) in [
        ('series_finished', review.finished),
        ('chapters_read', review.chapters),
        ('volumes_read', review.volumes),
      ])
        if (value.round() > 0)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _line(
                '${value.round()}',
                AppTypography.display(
                  color: c.text,
                  fontSize: large ? 56 : 30,
                  height: large ? 1.1 : null,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                l10n.translate(label).toUpperCase(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.displayLabel(
                  color: c.textMuted,
                  fontSize: large ? 13 : 9.5,
                ),
              ),
            ],
          ),
    ];
    if (large) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 20,
        children: figures,
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [for (final figure in figures) Expanded(child: figure)],
    );
  }

  Widget _genres(BuildContext context) {
    final c = context.colors;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        children: [
          for (final (i, genre) in shown.genres.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: c.accent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                genreLabel(genre.name).toUpperCase(),
                style: AppTypography.display(color: c.onAccent, fontSize: 12),
              ),
            ),
          ],
        ],
      ),
    );
  }

  static Widget _line(String text, TextStyle style) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Text(text, maxLines: 1, style: style),
  );
}

/// Five fill the width as one large and four small; fewer stand side by side.
class _Covers extends StatelessWidget {
  static const double _gap = 8;
  static const double _large = (YearInReviewImage._width - _gap) / 2;

  final List<Series> covers;

  const _Covers(this.covers);

  @override
  Widget build(BuildContext context) {
    const small = (_large - _gap) / 2;
    if (covers.length == 5) {
      return Row(
        children: [
          _Cover(covers.first, width: _large),
          const SizedBox(width: _gap),
          SizedBox(
            width: _large,
            child: Wrap(
              spacing: _gap,
              runSpacing: _gap,
              children: [
                for (final series in covers.skip(1))
                  _Cover(
                    series,
                    width: small,
                    height: (_large * 1.5 - _gap) / 2,
                  ),
              ],
            ),
          ),
        ],
      );
    }
    final gaps = _gap * (covers.length - 1);
    final width = covers.length < 2
        ? _large
        : (YearInReviewImage._width - gaps) / covers.length;
    return Row(
      children: [
        for (final (i, series) in covers.indexed) ...[
          if (i > 0) const SizedBox(width: _gap),
          _Cover(series, width: width),
        ],
      ],
    );
  }
}

class _Cover extends StatelessWidget {
  final Series series;
  final double width;
  final double? height;

  const _Cover(this.series, {required this.width, this.height});

  @override
  Widget build(BuildContext context) {
    final height = this.height ?? width * 1.5;
    Widget titled() => Container(
      color: context.colors.surfaceRaised,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(6),
      child: Text(
        series.displayTitle,
        textAlign: TextAlign.center,
        maxLines: 4,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.sans(
          color: context.colors.text,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    Widget cover = series.coverUrl.isEmpty
        ? titled()
        : Image(
            image: YearInReviewImage.coverOf(series),
            width: width,
            height: height,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, _, _) => titled(),
          );
    if (WidgetUtils.isRatingBlurred(series.contentRating)) {
      // responsive-ok: drawn once, at a fixed size
      cover = ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: cover,
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(width: width, height: height, child: cover),
    );
  }
}
