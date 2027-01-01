import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/core/widgets/mb_drawer.dart';
import 'package:mangabaka_app/core/widgets/mb_drawer_app_bar.dart';
import 'package:mangabaka_app/features/lists/widgets/library_list_dialogs.dart';
import 'package:mangabaka_app/features/series_review/controllers/series_review_controller.dart';
import 'package:mangabaka_app/features/series_review/models/review_item.dart';
import 'package:mangabaka_app/features/series_review/screens/series_review_deps.dart';
import 'package:mangabaka_app/features/series_review/widgets/review_list.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';

/// Library series that were merged or removed: a drawer on phones and tablets, a dialog on desktop.
class SeriesReviewScreen extends StatefulWidget {
  final SeriesReviewDeps Function() deps;

  const SeriesReviewScreen({
    super.key,
    this.deps = SeriesReviewDeps.fromLocator,
  });

  static Future<void> open(BuildContext context) => showMbDrawer<void>(
    context: context,
    builder: (_) => const SeriesReviewScreen(),
  );

  @override
  State<SeriesReviewScreen> createState() => _SeriesReviewScreenState();
}

class _SeriesReviewScreenState extends State<SeriesReviewScreen> {
  static const double _maxWidth = 720;

  late final SeriesReviewDeps _deps = widget.deps();
  late final SeriesReviewController _controller = _deps.controller();

  @override
  void initState() {
    super.initState();
    _controller.load();
  }

  @override
  void dispose() {
    _controller.dispose();
    _deps.dispose();
    super.dispose();
  }

  Future<void> _settle(List<ReviewItem> items) async {
    final kind = items.first.kind;
    final ok = await confirmListAction(
      context,
      icon: switch (kind) {
        ReviewKind.combine => Icons.call_merge_rounded,
        ReviewKind.move => Icons.arrow_forward_rounded,
        ReviewKind.removed => Icons.delete_outline_rounded,
      },
      title: switch (kind) {
        ReviewKind.combine => TransferLabels.tr('review_combine_confirm_title'),
        ReviewKind.move => TransferLabels.count(
          'review_move_confirm_title',
          items.length,
        ),
        ReviewKind.removed => TransferLabels.tr('review_remove_confirm_title'),
      },
      body: [
        kind == ReviewKind.move
            ? TransferLabels.count('review_move_confirm_body', items.length)
            : TransferLabels.tr('${_textKey(kind)}_confirm_body'),
        if (items.first.listsLeftOut case final count when count > 0)
          TransferLabels.count('review_lists_left_out', count),
      ].join('\n\n'),
      confirmLabel: TransferLabels.tr(_textKey(kind)),
      isDestructive: kind == ReviewKind.removed,
    );
    if (!ok || !mounted) return;
    final result = await _controller.settle(items);
    if (result == null || !mounted) return;
    final (outcome, errorKey) = result;
    if (outcome.failed > 0) {
      AppSnackBar.show(
        context,
        TransferLabels.count('review_n_failed', outcome.failed),
        detail: errorKey == null ? null : TransferLabels.tr(errorKey),
        isError: true,
      );
    } else if (outcome.movedOn > 0) {
      AppSnackBar.show(
        context,
        TransferLabels.count('transfer_n_moved_on', outcome.movedOn),
        kind: ToastKind.warning,
      );
    }
  }

  static String _textKey(ReviewKind kind) => switch (kind) {
    ReviewKind.combine => 'review_combine',
    ReviewKind.move => 'review_move',
    ReviewKind.removed => 'review_remove',
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) => PopScope(
      canPop: !_controller.isBusy,
      child: Scaffold(
        backgroundColor: context.colors.background,
        appBar: mbDrawerAppBar(
          context,
          title: TransferLabels.tr('review_title'),
          canLeave: !_controller.isBusy,
        ),
        body: SafeArea(
          top: false,
          bottom: false,
          child: WidgetUtils.responsiveConstraint(
            _body(context),
            maxWidth: _maxWidth,
          ),
        ),
      ),
    ),
  );

  Widget _body(BuildContext context) {
    if (_controller.items.isEmpty && _controller.isLoading) {
      return const Center(child: MbSpinner());
    }
    if (_controller.errorKey case final key? when _controller.items.isEmpty) {
      return _message(context, key, onRetry: _controller.load);
    }
    if (_controller.items.isEmpty && _controller.unresolved == 0) {
      return _message(context, 'review_empty');
    }
    return ReviewList(controller: _controller, onSettle: _settle);
  }

  Widget _message(BuildContext context, String key, {VoidCallback? onRetry}) {
    final c = context.colors;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(
              onRetry == null
                  ? Icons.check_circle_outline_rounded
                  : Icons.cloud_off_rounded,
              size: 44,
              color: c.textMuted,
            ),
            const SizedBox(height: 12),
            Text(
              TransferLabels.tr(key),
              textAlign: TextAlign.center,
              style: AppTypography.sans(color: c.textMuted, fontSize: 14),
            ),
            if (onRetry != null)
              TextButton(
                key: const ValueKey('review_retry'),
                onPressed: onRetry,
                child: Text(TransferLabels.tr('retry')),
              ),
          ],
        ),
      ),
    );
  }
}
