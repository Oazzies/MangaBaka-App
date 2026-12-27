import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/number_utils.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/core/widgets/status_strip.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/lists/models/library_list.dart';
import 'package:mangabaka_app/features/lists/widgets/list_action_menu.dart';
import 'package:mangabaka_app/features/lists/widgets/list_covers.dart';

class LibraryListTile extends StatelessWidget {
  final LibraryList list;
  final List<LibraryEntry> entries;
  final bool selecting;
  final bool selected;

  /// The list shown beside the master pane on wide screens.
  final bool active;
  final bool busy;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final ValueChanged<Rect?>? onMore;

  const LibraryListTile({
    super.key,
    required this.list,
    required this.entries,
    required this.onTap,
    this.selecting = false,
    this.selected = false,
    this.active = false,
    this.busy = false,
    this.onLongPress,
    this.onMore,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = LocalizationService();
    final highlight = selected || active;
    final meta = [
      l10n
          .translate('series_count')
          .replaceAll('{count}', NumberUtils.formatCount(entries.length)),
      if (list.isPrivate) l10n.translate('lists_private'),
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Material(
        color: highlight ? c.surfaceRaised : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
            child: Row(
              children: [
                _Leading(
                  entries: entries,
                  isPrivate: list.isPrivate,
                  selected: selected,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        list.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.sans(
                          color: c.text,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.sans(
                          color: c.textMuted,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 10),
                      StatusStrip(
                        counts: StatusStrip.count(entries.map((e) => e.state)),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 44,
                  height: 44,
                  child: busy
                      ? const Center(child: MbSpinner(size: 18))
                      : (onMore != null && !selecting)
                      ? Builder(
                          builder: (context) => IconButton(
                            tooltip: l10n.translate('more_options'),
                            icon: Icon(
                              Icons.more_vert_rounded,
                              color: c.textMuted,
                            ),
                            onPressed: () => onMore!(globalRectOf(context)),
                          ),
                        )
                      : Icon(Icons.chevron_right_rounded, color: c.textMuted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Leading extends StatelessWidget {
  final List<LibraryEntry> entries;
  final bool isPrivate;
  final bool selected;

  const _Leading({
    required this.entries,
    required this.isPrivate,
    required this.selected,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Stack(
      alignment: Alignment.center,
      children: [
        ListCovers(
          entries: entries,
          emptyIcon: isPrivate
              ? Icons.lock_rounded
              : Icons.format_list_bulleted_rounded,
        ),
        IgnorePointer(
          child: AnimatedScale(
            scale: selected ? 1 : 0,
            duration: AppMotion.base,
            curve: selected ? AppMotion.overshoot : AppMotion.exit,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: c.accent,
                shape: BoxShape.circle,
                border: Border.all(color: c.background, width: 2),
              ),
              child: Icon(Icons.check_rounded, size: 20, color: c.onAccent),
            ),
          ),
        ),
      ],
    );
  }
}
