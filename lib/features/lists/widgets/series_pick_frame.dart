import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/features/lists/widgets/list_form_header.dart';

/// A search over series to pick from. Beside the keyboard of a phone on its side only the search
/// and [results] are left, with [submit] on the search's own row.
class SeriesPickFrame extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget search;
  final Widget results;
  final Widget Function({required bool compact})? submit;

  const SeriesPickFrame({
    super.key,
    required this.title,
    required this.subtitle,
    required this.search,
    required this.results,
    this.submit,
  });

  static const double _compactBelow = 260;
  static const double _maxSubmitWidth = 220;

  @override
  Widget build(BuildContext context) => DerivedLayoutBuilder<bool>(
    derive: (c) => c.maxHeight < _compactBelow,
    builder: (context, compact) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!compact)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 8, 0),
            child: ListFormHeader(title: title, subtitle: subtitle),
          ),
        // Keyed, so the field keeps its text and the keyboard when the header goes.
        Padding(
          key: const ValueKey('pick_search'),
          padding: compact
              ? const EdgeInsets.fromLTRB(8, 16, 12, 4)
              : const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: Row(
            children: [
              if (compact)
                IconButton(
                  tooltip: LocalizationService().translate('close'),
                  icon: Icon(
                    Icons.close_rounded,
                    color: context.colors.textMuted,
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              Expanded(key: const ValueKey('pick_field'), child: search),
              if (compact && submit != null) ...[
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _maxSubmitWidth),
                  child: submit!(compact: true),
                ),
              ],
            ],
          ),
        ),
        Expanded(key: const ValueKey('pick_results'), child: results),
        if (!compact)
          submit == null
              ? const SizedBox(height: 12)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: submit!(compact: false),
                ),
      ],
    ),
  );
}
