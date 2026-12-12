import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/widgets/adaptive_form.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';
import 'package:mangabaka_app/features/stacks/widgets/stack_series_search.dart';

export 'package:mangabaka_app/features/stacks/widgets/stack_series_search.dart';

Future<void> showStackSeriesPicker(
  BuildContext context, {
  required SeriesSearchService searchService,
  required bool Function(String seriesId) isAdded,
  required void Function(Series series) onToggle,
}) {
  final l10n = LocalizationService();
  return showAdaptiveForm<void>(
    context: context,
    title: l10n.translate('stacks_add_series'),
    scrollable: false,
    builder: (context) => AdaptiveFormFrame(
      title: l10n.translate('stacks_add_series'),
      closeLabel: l10n.translate('done'),
      child: StackSeriesSearch(
        searchService: searchService,
        isAdded: isAdded,
        onToggle: onToggle,
        autofocus: true,
      ),
    ),
  );
}
