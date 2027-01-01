import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/mb_reveal.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/widgets/library_status_banner.dart';
import 'package:mangabaka_app/features/series_review/screens/series_review_screen.dart';
import 'package:mangabaka_app/features/series_review/services/series_review_loader.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';

/// Shows itself only while the library holds series that were merged or removed.
class SeriesReviewBanner extends StatelessWidget {
  final Stream<List<LibraryEntry>>? entries;

  const SeriesReviewBanner({super.key, required this.entries});

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: entries,
    builder: (context, snapshot) => ListenableBuilder(
      listenable: SettingsManager(),
      builder: (context, _) => _banner(
        context,
        // The builder holds on to its last data when the session ends and the stream goes.
        entries == null ? const [] : snapshot.data ?? const [],
      ),
    ),
  );

  Widget _banner(BuildContext context, List<LibraryEntry> entries) {
    final count = SeriesReviewLoader.flaggedIn(entries).length;
    final c = context.colors;
    return MbReveal(
      child: count == 0
          ? null
          : LibraryStatusBanner(
              message: TransferLabels.count('review_banner', count),
              icon: Icons.call_merge_rounded,
              color: c.accent,
              action: TextButton(
                key: const ValueKey('review_open'),
                onPressed: () => SeriesReviewScreen.open(context),
                child: Text(
                  TransferLabels.tr('review_open'),
                  style: AppTypography.sans(
                    color: c.accent,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
    );
  }
}
