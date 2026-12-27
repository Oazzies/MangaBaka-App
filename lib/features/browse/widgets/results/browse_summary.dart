import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/widgets/mb_reveal.dart';
import 'package:mangabaka_app/features/browse/controllers/browse_controller.dart';
import 'package:mangabaka_app/features/browse/models/browse_type.dart';
import 'package:mangabaka_app/features/browse/widgets/browse_type_tabs.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/filter_chips_row.dart';
import 'package:mangabaka_app/features/browse/widgets/results/browse_result_count.dart';
import 'package:mangabaka_app/features/series/services/metadata_service.dart';

class BrowseSummary extends StatelessWidget {
  /// A keyboard on a phone on its side leaves less, and these two rows would take all of it.
  static const double minHeightAround = 160;

  final BrowseController controller;
  final MetadataService metadata;

  const BrowseSummary({
    super.key,
    required this.controller,
    required this.metadata,
  });

  @override
  Widget build(BuildContext context) => MbReveal(
    child: controller.isIdle && controller.currentType == BrowseType.series
        ? null
        : _rows(),
  );

  Widget _rows() => Column(
    children: [
      BrowseTypeTabs(
        selectedType: controller.currentType,
        onTypeChanged: controller.setType,
        // Filters only apply to series.
        enabled: controller.currentFilters.isEmpty,
      ),
      ValueListenableBuilder<bool>(
        valueListenable: controller.sortsByRelevance,
        builder: (context, relevanceOnly, _) => FilterChipsRow(
          filters: controller.currentFilters,
          onFiltersChanged: controller.updateFilters,
          metadata: metadata,
          relevanceOnly: relevanceOnly,
          leading: BrowseResultCount(
            total: controller.totalResults,
            isCapped: controller.isTotalCapped,
            typeLabel: LocalizationService().translate(
              controller.currentType.name,
            ),
          ),
        ),
      ),
    ],
  );
}
