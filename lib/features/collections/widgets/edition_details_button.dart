import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
// import-direction-ok: shared by the browse and publisher edition rows, which both pick by layout
import 'package:mangabaka_app/desktop/desktop_layout.dart';
// import-direction-ok: shared by the browse and publisher edition rows, which both pick by layout
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/collections/models/edition.dart';
import 'package:mangabaka_app/features/collections/screens/edition_detail_screen.dart';

/// Beside an edition row, whose own tap filters collections by that edition.
class EditionDetailsButton extends StatelessWidget {
  final Edition edition;

  const EditionDetailsButton({super.key, required this.edition});

  static const IconData icon = Icons.info_outline_rounded;

  @override
  Widget build(BuildContext context) {
    if (edition.id.isEmpty) return const SizedBox.shrink();
    final tooltip = LocalizationService().translate('edition_details');
    final color = context.colors.textMuted;
    void open() =>
        EditionDetailScreen.open(context, id: edition.id, initial: edition);
    if (DesktopLayout.isActive(context)) {
      return DesktopIconButton(
        icon: icon,
        tooltip: tooltip,
        color: color,
        onPressed: open,
      );
    }
    return WidgetUtils.tooltip(
      message: tooltip,
      child: IconButton(
        icon: Icon(icon, color: color),
        onPressed: open,
      ),
    );
  }
}
