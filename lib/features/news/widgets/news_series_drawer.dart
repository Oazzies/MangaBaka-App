import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/core/widgets/mb_drawer.dart';
import 'package:mangabaka_app/core/widgets/mb_drawer_app_bar.dart';
import 'package:mangabaka_app/features/news/widgets/news_cover.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

/// Every series an article is about, built as it scrolls: a release list has up to ninety.
class NewsSeriesDrawer extends StatelessWidget {
  final List<Series> series;

  /// The bookmarks follow it while the drawer is open.
  final Listenable library;
  final Widget Function(BuildContext context, Series series) coverBuilder;

  const NewsSeriesDrawer({
    super.key,
    required this.series,
    required this.library,
    required this.coverBuilder,
  });

  static const double _minWidth = 96;

  static String titleOf(List<Series> series) => LocalizationService()
      .translate('series_count')
      .replaceAll('{count}', '${series.length}');

  static Future<void> open(
    BuildContext context, {
    required List<Series> series,
    required Listenable library,
    required Widget Function(BuildContext context, Series series) coverBuilder,
  }) => showMbDrawer<void>(
    context: context,
    builder: (_) => NewsSeriesDrawer(
      series: series,
      library: library,
      coverBuilder: coverBuilder,
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: mbDrawerAppBar(context, title: titleOf(series)),
    body: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppConstants.horizontalPadding,
      ),
      child: DerivedLayoutBuilder<int>(
        derive: (constraints) =>
            NewsCoverRow.slotsFor(constraints.maxWidth, minWidth: _minWidth),
        builder: (context, slots) => ListenableBuilder(
          listenable: library,
          builder: (context, _) => ListView.builder(
            padding: EdgeInsets.only(
              top: 8,
              bottom: 16 + MediaQuery.paddingOf(context).bottom,
            ),
            itemCount: (series.length / slots).ceil(),
            itemBuilder: (context, row) => Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: NewsCoverRow(
                slots: slots,
                children: [
                  for (final s in series.skip(row * slots).take(slots))
                    coverBuilder(context, s),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
