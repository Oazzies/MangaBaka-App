import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/design/mb_cover.dart';
import 'package:mangabaka_app/core/widgets/design/mb_skeleton.dart';
import 'package:mangabaka_app/features/news/models/news.dart';

class _NewsFrame extends StatelessWidget {
  final Color color;
  final Widget? cover;
  final Widget title;
  final Widget source;

  const _NewsFrame({
    required this.color,
    required this.cover,
    required this.title,
    required this.source,
  });

  static const double _pad = 10;
  static const double _coverWidth = 72;
  static const double _coverHeight = _coverWidth * 1.5;
  static const double _titleSize = 14;
  static const double _titleLine = 1.3;
  static const int _titleLines = 4;
  static const double _sourceSize = 11.5;

  static double heightOf(BuildContext context) {
    final text = MediaQuery.textScalerOf(
      context,
    ).scale(_titleSize * _titleLine * _titleLines + _sourceSize * 1.4);
    return (text + 8 > _coverHeight ? text + 8 : _coverHeight) + _pad * 2;
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(_pad),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(AppConstants.cardRadius),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (cover case final cover?) ...[cover, const SizedBox(width: 12)],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: title),
              source,
            ],
          ),
        ),
      ],
    ),
  );
}

class HomeNewsCard extends StatelessWidget {
  final News news;
  final Color color;

  const HomeNewsCard({super.key, required this.news, required this.color});

  static double heightOf(BuildContext context) => _NewsFrame.heightOf(context);

  String get _source {
    final date = DateTime.tryParse(news.publishedAt);
    return [
      news.source,
      if (date != null) DateFormat('d MMM', 'en_US').format(date),
    ].where((part) => part.isNotEmpty).join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final about = news.series.where((s) => s.coverUrl.isNotEmpty).firstOrNull;
    return _NewsFrame(
      color: color,
      cover: about == null
          ? null
          : MbCover(
              url: about.coverUrl,
              width: _NewsFrame._coverWidth,
              radius: 10,
              memCacheWidth: WidgetUtils.decodeWidth(
                context,
                _NewsFrame._coverWidth,
              ),
              blurred: WidgetUtils.isRatingBlurred(about.contentRating),
            ),
      title: Text(
        news.title,
        maxLines: _NewsFrame._titleLines,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.sans(
          color: c.text,
          fontSize: _NewsFrame._titleSize,
          fontWeight: FontWeight.w600,
          height: _NewsFrame._titleLine,
        ),
      ),
      source: Text(
        _source,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.sans(
          color: c.textMuted,
          fontSize: _NewsFrame._sourceSize,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

class HomeNewsSkeleton extends StatelessWidget {
  const HomeNewsSkeleton({super.key});

  @override
  Widget build(BuildContext context) => _NewsFrame(
    color: context.colors.surface,
    cover: const MbSkeleton(
      width: _NewsFrame._coverWidth,
      height: _NewsFrame._coverHeight,
      radius: 10,
    ),
    title: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final width in const [1.0, 0.92, 0.6])
          MbSkeleton.line(
            context,
            fontSize: _NewsFrame._titleSize,
            widthFactor: width,
            lineHeight: _NewsFrame._titleLine,
          ),
      ],
    ),
    source: MbSkeleton.line(
      context,
      fontSize: _NewsFrame._sourceSize,
      widthFactor: 0.5,
    ),
  );
}
