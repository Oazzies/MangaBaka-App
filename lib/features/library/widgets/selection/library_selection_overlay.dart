import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';
import 'package:mangabaka_app/features/library/controllers/library_selection_controller.dart';
import 'package:mangabaka_app/features/lists/widgets/lists_selection_bar.dart';

/// [child] with the selection bar and the "Select all N" pill floating over its bottom edge.
class LibrarySelectionOverlay extends StatelessWidget {
  /// Height of the bar and the pill above it, which the list under them scrolls past.
  static const double clearance = 128;

  final LibrarySelectionController selection;
  final List<SelectionAction> Function(BuildContext context) actions;
  final VoidCallback? onSelectAll;

  /// Work of the owner's own, such as removing from a list, that also holds the bar.
  final bool busy;
  final double bottom;
  final Widget child;

  const LibrarySelectionOverlay({
    super.key,
    required this.selection,
    required this.actions,
    required this.child,
    this.onSelectAll,
    this.busy = false,
    this.bottom = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(child: child),
        Positioned(
          left: 0,
          right: 0,
          bottom: bottom,
          child: ListenableBuilder(
            listenable: selection,
            builder: (context, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _SelectAllPill(
                  count: selection.selectAllCount,
                  onTap: selection.selectAllMatching,
                ),
                ListsSelectionBar(
                  visible: selection.isSelecting,
                  count: selection.count,
                  busy: busy || selection.busy,
                  onClose: selection.clear,
                  onSelectAll: onSelectAll,
                  actions: actions(context),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Always built, so its slot never appears late; it only fades and slides.
class _SelectAllPill extends StatelessWidget {
  final int? count;
  final VoidCallback onTap;

  const _SelectAllPill({required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final shown = count != null;
    final label = LocalizationService()
        .translate('bulk_select_all_count')
        .replaceAll('{count}', '${count ?? ''}');
    return IgnorePointer(
      ignoring: !shown,
      child: AnimatedSlide(
        offset: shown ? Offset.zero : const Offset(0, 0.5),
        duration: AppMotion.base,
        curve: shown ? AppMotion.enter : AppMotion.exit,
        child: AnimatedOpacity(
          opacity: shown ? 1 : 0,
          duration: AppMotion.fast,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: MbPill(
              key: const ValueKey('bulk_select_all_matching'),
              label: label,
              icon: Icons.select_all_rounded,
              selected: true,
              onTap: shown ? onTap : null,
            ),
          ),
        ),
      ),
    );
  }
}
