import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/adaptive_sheet.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/filter_sheet_header.dart';
import 'package:mangabaka_app/features/home/models/upcoming_filter.dart';
import 'package:mangabaka_app/features/series/utils/series_labels.dart';

class UpcomingFilterSheet extends StatefulWidget {
  final UpcomingFilter initial;
  final UpcomingFilterOptions options;
  final ValueChanged<UpcomingFilter> onApply;

  const UpcomingFilterSheet({
    super.key,
    required this.initial,
    required this.options,
    required this.onApply,
  });

  static Future<void> show(
    BuildContext context, {
    required UpcomingFilter initial,
    required UpcomingFilterOptions options,
    required ValueChanged<UpcomingFilter> onApply,
  }) => showAdaptiveSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.colors.surface,
    builder: (_) => UpcomingFilterSheet(
      initial: initial,
      options: options,
      onApply: onApply,
    ),
  );

  @override
  State<UpcomingFilterSheet> createState() => _UpcomingFilterSheetState();
}

class _UpcomingFilterSheetState extends State<UpcomingFilterSheet> {
  late UpcomingFilter _filter = widget.initial;

  void _set(UpcomingFilter filter) => setState(() => _filter = filter);

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final options = widget.options;
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AdaptiveSheetHandle(width: 40, topSpacing: 12),
          FilterSheetHeader(
            activeCount: _filter.count,
            onReset: () => _set(const UpcomingFilter()),
            onApply: () {
              widget.onApply(_filter);
              Navigator.pop(context);
            },
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppConstants.horizontalPadding,
                0,
                AppConstants.horizontalPadding,
                16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Choices(
                    title: l10n.translate('upcoming_format'),
                    counts: options.formats,
                    picked: _filter.formats,
                    label: SeriesLabels.medium,
                    onTap: (v) => _set(_filter.toggleFormat(v)),
                  ),
                  _Choices(
                    title: l10n.translate('type'),
                    counts: options.types,
                    picked: _filter.types,
                    label: SeriesLabels.type,
                    onTap: (v) => _set(_filter.toggleType(v)),
                  ),
                  _Choices(
                    title: l10n.translate('publishers'),
                    counts: options.publishers,
                    picked: _filter.publishers,
                    label: (v) => v,
                    onTap: (v) => _set(_filter.togglePublisher(v)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Choices extends StatelessWidget {
  final String title;
  final Map<String, int> counts;
  final Set<String> picked;
  final String Function(String value) label;
  final ValueChanged<String> onTap;

  const _Choices({
    required this.title,
    required this.counts,
    required this.picked,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title.toUpperCase(),
          style: AppTypography.displayLabel(
            color: context.colors.textMuted,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            // A picked value stays listed when no loaded release has it any more.
            for (final value in {...counts.keys, ...picked})
              MbPill(
                label: label(value),
                trailingText: '${counts[value] ?? 0}',
                selected: picked.contains(value),
                onTap: () => onTap(value),
              ),
          ],
        ),
      ],
    ),
  );
}
