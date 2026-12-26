import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';
import 'package:mangabaka_app/core/widgets/mb_drawer_app_bar.dart';
import 'package:mangabaka_app/core/widgets/mb_reveal.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';

enum TransferTab { import, export }

/// The bar on top, the import/export switch, and the pane that is up, which slides over to the
/// next one.
class TransferFrame extends StatelessWidget {
  final String title;
  final String? subtitle;

  /// Null hides the switch: halfway through an import there is nothing to switch to.
  final TransferTab? tab;
  final ValueChanged<TransferTab> onTab;
  final bool canLeave;

  /// Null closes the whole screen.
  final VoidCallback? onBack;

  /// Stands in the middle of a desktop page instead of under its title.
  final bool isCentered;
  final Key paneKey;
  final Widget child;

  const TransferFrame({
    super.key,
    required this.title,
    required this.subtitle,
    required this.tab,
    required this.onTab,
    required this.canLeave,
    required this.onBack,
    required this.isCentered,
    required this.paneKey,
    required this.child,
  });

  static const double _maxWidth = 960;

  /// The panes keep this much to their own edges.
  static const double _paneInset = 16;

  @override
  Widget build(BuildContext context) {
    final desktop = DesktopLayout.isActive(context);
    final pane = AnimatedSwitcher(
      duration: AppMotion.base,
      switchInCurve: AppMotion.enter,
      switchOutCurve: AppMotion.exit,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: animation.drive(
            Tween(begin: const Offset(0.06, 0), end: Offset.zero),
          ),
          child: child,
        ),
      ),
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      child: KeyedSubtree(
        key: paneKey,
        child: desktop && !isCentered
            ? Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: DesktopTokens.pagePadding - _paneInset,
                ),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: _maxWidth),
                    child: child,
                  ),
                ),
              )
            : WidgetUtils.responsiveConstraint(child, maxWidth: _maxWidth),
      ),
    );
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: desktop
          ? null
          : mbDrawerAppBar(
              context,
              title: title,
              onBack: onBack,
              canLeave: canLeave,
            ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (desktop) _desktopHeader(context) else _switch(),
          Expanded(child: pane),
        ],
      ),
    );
  }

  Widget _desktopHeader(BuildContext context) => DesktopPageHeader(
    title: title,
    subtitle: subtitle,
    leading: DesktopIconButton(
      icon: Icons.arrow_back_rounded,
      tooltip: TransferLabels.tr('back'),
      onPressed: canLeave
          ? onBack ?? () => Navigator.of(context).maybePop()
          : null,
      filled: true,
    ),
    actions: [
      if (tab case final current?)
        DesktopSegmented<TransferTab>(
          value: current,
          onChanged: onTab,
          segments: [
            (
              TransferTab.import,
              TransferLabels.tr('import_tab'),
              Icons.file_download_rounded,
            ),
            (
              TransferTab.export,
              TransferLabels.tr('export_tab'),
              Icons.file_upload_rounded,
            ),
          ],
        ),
    ],
  );

  Widget _switch() => MbReveal(
    child: tab == null
        ? null
        : WidgetUtils.responsiveConstraint(
            maxWidth: _maxWidth,
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Row(
                children: [
                  _pill(
                    TransferTab.import,
                    'import_tab',
                    Icons.file_download_rounded,
                  ),
                  const SizedBox(width: 8),
                  _pill(
                    TransferTab.export,
                    'export_tab',
                    Icons.file_upload_rounded,
                  ),
                ],
              ),
            ),
          ),
  );

  Widget _pill(TransferTab value, String label, IconData icon) => Expanded(
    child: MbPill(
      key: ValueKey('transfer_tab_${value.name}'),
      icon: icon,
      label: TransferLabels.tr(label),
      selected: tab == value,
      expand: true,
      onTap: () => onTab(value),
    ),
  );
}
