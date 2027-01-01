import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/features/library/models/waiting_edit.dart';
import 'package:mangabaka_app/features/library/services/edits/waiting_edits.dart';
import 'package:mangabaka_app/features/library/widgets/waiting/waiting_edits_sheet.dart';

/// Takes no room while nothing waits.
class WaitingEditsButton extends StatelessWidget {
  static const IconData icon = Icons.cloud_upload_outlined;

  final WaitingEdits edits;

  const WaitingEditsButton({super.key, required this.edits});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ValueListenableBuilder<List<WaitingEdit>>(
      valueListenable: edits.list,
      builder: (context, waiting, _) {
        if (waiting.isEmpty) return const SizedBox.shrink();
        return WidgetUtils.tooltip(
          message: LocalizationService().translate('waiting_edits_title'),
          child: IconButton(
            key: const ValueKey('library_open_waiting_edits'),
            icon: Badge.count(
              count: waiting.changes,
              backgroundColor: c.accent,
              textColor: c.onAccent,
              child: Icon(icon, color: c.text),
            ),
            onPressed: () => showWaitingEditsSheet(context, edits),
          ),
        );
      },
    );
  }
}
