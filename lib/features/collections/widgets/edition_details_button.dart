import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/features/collections/models/edition.dart';
import 'package:mangabaka_app/features/collections/screens/edition_detail_screen.dart';

/// Beside an edition row, whose own tap filters collections by that edition.
class EditionDetailsButton extends StatelessWidget {
  final Edition edition;

  const EditionDetailsButton({super.key, required this.edition});

  static const IconData icon = Icons.info_outline_rounded;

  static String tooltip() => LocalizationService().translate('edition_details');

  static void open(BuildContext context, Edition edition) =>
      EditionDetailScreen.open(context, id: edition.id, initial: edition);

  @override
  Widget build(BuildContext context) {
    if (edition.id.isEmpty) return const SizedBox.shrink();
    return WidgetUtils.tooltip(
      message: tooltip(),
      child: IconButton(
        icon: Icon(icon, color: context.colors.textMuted),
        onPressed: () => open(context, edition),
      ),
    );
  }
}
