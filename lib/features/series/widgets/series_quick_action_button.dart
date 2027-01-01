import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/features/series/widgets/complete_series_dialog.dart';
import 'package:mangabaka_app/features/series/widgets/progress_overflow_dialog.dart';

class SeriesQuickActionButton extends StatefulWidget {
  final Series series;
  final LibraryEntry? entry;
  final LibraryService library;
  final ValueChanged<int?>? onOptimisticProgressChanged;

  const SeriesQuickActionButton({
    super.key,
    required this.series,
    required this.library,
    this.entry,
    this.onOptimisticProgressChanged,
  });

  @override
  State<SeriesQuickActionButton> createState() =>
      _SeriesQuickActionButtonState();
}

class _SeriesQuickActionButtonState extends State<SeriesQuickActionButton> {
  int? _optimisticProgress;

  /// Until the last tap is answered, each queued write shows its own, older number in the entry.
  int _waiting = 0;

  @override
  void didUpdateWidget(covariant SeriesQuickActionButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_waiting == 0 &&
        oldWidget.entry?.progressChapter != widget.entry?.progressChapter) {
      _optimisticProgress = null;
    }
  }

  void _onAnswered({required bool isSaved}) {
    _waiting--;
    if (_waiting > 0 || !mounted) return;
    // The answer can arrive before the list shows the local copy.
    final shown = widget.entry?.progressChapter ?? 0;
    if (isSaved && shown < (_optimisticProgress ?? 0)) return;
    setState(() => _optimisticProgress = null);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.entry == null) return const SizedBox.shrink();

    final totalChapters = int.tryParse(widget.series.totalChapters) ?? 0;
    final currentProgress =
        _optimisticProgress ?? widget.entry?.progressChapter ?? 0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            '$currentProgress${totalChapters > 0 ? ' / $totalChapters' : ''}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.sans(
              color: context.colors.accent,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ),
        const SizedBox(width: 10),
        WidgetUtils.tooltip(
          message: LocalizationService().translate('update_progress'),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _handlePress(widget.entry!),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                height: 38,
                width: 48,
                decoration: BoxDecoration(
                  color: context.colors.accent,
                  shape: BoxShape.rectangle,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Text(
                    '+1',
                    style: AppTypography.sans(
                      color: context.colors.background,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _handlePress(LibraryEntry entry) async {
    final libraryService = widget.library;

    final totalChapters = int.tryParse(widget.series.totalChapters);
    final currentProgress = _optimisticProgress ?? entry.progressChapter ?? 0;
    final newProgress = currentProgress + 1;

    final allowed = await confirmProgressOverflow(
      context,
      newValue: newProgress,
      total: totalChapters,
      isChapter: true,
      seriesStatus: widget.series.status,
    );
    if (!allowed || !mounted) return;

    setState(() {
      _optimisticProgress = newProgress;
      _waiting++;
    });
    widget.onOptimisticProgressChanged?.call(newProgress);

    try {
      try {
        await libraryService.updateLibraryEntryProgress(
          widget.series.id,
          progressChapter: newProgress,
        );
        _onAnswered(isSaved: true);
      } catch (_) {
        _onAnswered(isSaved: false);
        rethrow;
      }
      if (mounted) {
        await maybePromptCompleteSeries(
          context,
          series: widget.series,
          entry: entry,
          libraryService: libraryService,
          previousChapter: currentProgress,
          updatedChapter: newProgress,
        );
      }
    } catch (e) {
      if (mounted) {
        if (_waiting == 0) widget.onOptimisticProgressChanged?.call(null);
        AppSnackBar.show(
          context,
          LocalizationService().translate('an_error_occurred'),
          isError: true,
        );
      }
    }
  }
}
