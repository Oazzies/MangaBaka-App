import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/features/series/widgets/mb_card.dart';

/// Renders nothing when [rows] is empty, so a section with no data leaves no gap.
class InfoRowsCard extends StatelessWidget {
  final String label;
  final List<Widget> rows;

  const InfoRowsCard({super.key, required this.label, required this.rows});

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    return MbCard(
      label: label,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              Divider(height: 1, thickness: 1, color: context.colors.border),
            rows[i],
          ],
        ],
      ),
    );
  }
}
