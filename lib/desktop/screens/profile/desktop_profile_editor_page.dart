import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';

/// The profile editor in the desktop shell, framed the way the stack editor is.
class DesktopProfileEditorPage extends StatelessWidget {
  final String title;
  final bool saving;
  final bool enabled;
  final VoidCallback? onClose;
  final VoidCallback onSave;
  final Widget body;

  const DesktopProfileEditorPage({
    super.key,
    required this.title,
    required this.saving,
    required this.enabled,
    required this.onClose,
    required this.onSave,
    required this.body,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.colors.background,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DesktopPageHeader(
          leading: DesktopIconButton(
            icon: Icons.close_rounded,
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: onClose,
          ),
          title: title,
          actions: [
            if (saving)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: SizedBox(width: 22, height: 22, child: MbSpinner()),
              )
            else
              DesktopPillButton(
                label: LocalizationService().translate('save'),
                icon: Icons.check_rounded,
                primary: true,
                onPressed: enabled ? onSave : null,
              ),
          ],
        ),
        Expanded(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: DesktopTokens.maxPageWidth,
              ),
              child: body,
            ),
          ),
        ),
      ],
    ),
  );
}
