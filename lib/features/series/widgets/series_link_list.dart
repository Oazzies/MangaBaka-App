import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/navigation/external_links.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/link_chip.dart';
import 'package:mangabaka_app/features/series/models/series_link.dart';

/// Builds the chips from [SeriesLink] fields here, so core's link chip never has to recognise
/// a feature type.
class SeriesLinkList extends StatelessWidget {
  final List<SeriesLink> links;

  const SeriesLinkList({super.key, required this.links});

  static Widget? _chip(SeriesLink link) {
    final uri = ExternalLinks.parse(link.url);
    if (uri == null) return null;
    final domain = uri.host.replaceFirst('www.', '');
    return HoverableLinkChip(
      uri: uri,
      faviconUrl: 'https://www.google.com/s2/favicons?domain=$domain&sz=64',
      displayName: link.nameDisplay.isEmpty ? domain : link.nameDisplay,
      language: link.language?.toUpperCase(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chips = links.map(_chip).whereType<Widget>().toList();
    if (chips.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Text(
            LocalizationService().translate('publisher_links').toUpperCase(),
            style: AppTypography.displayLabel(
              color: context.colors.textMuted,
              fontSize: 11.5,
            ),
          ),
        ),
        Wrap(spacing: 12, runSpacing: 12, children: chips),
        const SizedBox(height: 16),
      ],
    );
  }
}
