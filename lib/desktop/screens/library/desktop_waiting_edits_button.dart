import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/library/models/waiting_edit.dart';
import 'package:mangabaka_app/features/library/services/edits/waiting_edits.dart';
import 'package:mangabaka_app/features/library/widgets/waiting/waiting_edits_button.dart';
import 'package:mangabaka_app/features/library/widgets/waiting/waiting_edits_sheet.dart';

/// First in the header, so that the other buttons stay in place when it comes and goes.
class DesktopWaitingEditsButton extends StatelessWidget {
  final WaitingEdits edits;

  const DesktopWaitingEditsButton({super.key, required this.edits});

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<List<WaitingEdit>>(
        valueListenable: edits.list,
        builder: (context, waiting, _) => waiting.isEmpty
            ? const SizedBox.shrink()
            : DesktopPillButton(
                key: const ValueKey('desktop_open_waiting_edits'),
                label: '${waiting.changes}',
                icon: WaitingEditsButton.icon,
                tooltip: LocalizationService().translate('waiting_edits_title'),
                onPressed: () => showWaitingEditsSheet(context, edits),
              ),
      );
}
