import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';
import 'package:mangabaka_app/core/widgets/design/mb_progress_bar.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/core/widgets/mb_drawer.dart';
import 'package:mangabaka_app/core/widgets/mb_drawer_app_bar.dart';
import 'package:mangabaka_app/features/transfer/controllers/import_review.dart';
import 'package:mangabaka_app/features/transfer/models/import_row.dart';
import 'package:mangabaka_app/features/transfer/widgets/conflict_card.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';

/// Every series on which the library and the import disagree. One left open stays as it is.
class ResolveConflictsScreen extends StatefulWidget {
  final ImportReview review;
  final String sourceName;

  const ResolveConflictsScreen({
    super.key,
    required this.review,
    required this.sourceName,
  });

  static Future<void> open(
    BuildContext context, {
    required ImportReview review,
    required String sourceName,
  }) => showMbDrawer<void>(
    context: context,
    builder: (_) =>
        ResolveConflictsScreen(review: review, sourceName: sourceName),
  );

  @override
  State<ResolveConflictsScreen> createState() => _ResolveConflictsScreenState();
}

class _ResolveConflictsScreenState extends State<ResolveConflictsScreen> {
  static const double _maxWidth = 720;

  /// Below this the shortcuts scroll along, or a phone on its side has no room left for the cards.
  static const double _shortBelow = 420;

  late final List<ImportRow> _rows = [...widget.review.of(RowKind.conflict)];

  @override
  Widget build(BuildContext context) {
    final review = widget.review;
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: mbDrawerAppBar(
        context,
        title: TransferLabels.tr('transfer_resolve_title'),
      ),
      body: WidgetUtils.responsiveConstraint(
        ListenableBuilder(
          listenable: review,
          builder: (context, _) => DerivedLayoutBuilder<bool>(
            derive: (constraints) => constraints.maxHeight < _shortBelow,
            builder: (context, isShort) => Column(
              children: [
                if (!isShort) _head(review),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.only(bottom: 4),
                    itemCount: _rows.length + 1,
                    itemBuilder: (_, i) => i == 0
                        ? isShort
                              ? _head(review)
                              : const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                            child: MbEntrance(
                              index: i,
                              child: ConflictCard(
                                key: ValueKey('conflict_${_rows[i - 1].index}'),
                                review: review,
                                row: _rows[i - 1],
                                sourceName: widget.sourceName,
                              ),
                            ),
                          ),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: MbPrimaryButton(
                      key: const ValueKey('resolve_done'),
                      label: TransferLabels.tr('done'),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        maxWidth: _maxWidth,
      ),
    );
  }

  Widget _head(ImportReview review) => Column(
    children: [
      _Progress(
        resolved: _rows.where((r) => r.isResolved).length,
        total: _rows.length,
      ),
      MbPillStrip(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        pills: [
          MbPill(
            key: const ValueKey('resolve_furthest'),
            icon: Icons.double_arrow_rounded,
            label: TransferLabels.tr('transfer_furthest'),
            onTap: review.chooseFurthestRead,
          ),
          MbPill(
            key: const ValueKey('resolve_library'),
            icon: Icons.bookmark_rounded,
            label: TransferLabels.tr('transfer_keep_library'),
            onTap: () => review.chooseSideForAll(Side.library),
          ),
          MbPill(
            key: const ValueKey('resolve_import'),
            icon: Icons.file_download_rounded,
            label: TransferLabels.tr('transfer_use_import'),
            onTap: () => review.chooseSideForAll(Side.imported),
          ),
        ],
      ),
    ],
  );
}

class _Progress extends StatelessWidget {
  final int resolved;
  final int total;

  const _Progress({required this.resolved, required this.total});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: Row(
        children: [
          Expanded(
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: total == 0 ? 1 : resolved / total),
              duration: AppMotion.slow,
              curve: AppMotion.enter,
              builder: (_, value, _) => MbProgressBar(value: value, height: 6),
            ),
          ),
          const SizedBox(width: 14),
          Text(
            '$resolved / $total',
            style: AppTypography.display(color: c.text, fontSize: 14),
          ),
        ],
      ),
    );
  }
}
