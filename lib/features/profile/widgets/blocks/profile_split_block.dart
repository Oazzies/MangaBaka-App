import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/features/profile/models/profile_block.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_blocks_view.dart';

/// Two columns side by side when there is room for both, one above the other otherwise.
class ProfileSplitBlock extends StatelessWidget {
  /// Narrower than this a column would be too narrow for a stats grid or a row of covers.
  static const double _sideBySideFrom = 600;

  final SplitBlock block;
  final ProfileBlockOptions options;

  const ProfileSplitBlock({
    super.key,
    required this.block,
    required this.options,
  });

  @override
  Widget build(BuildContext context) {
    final keys = ProfileBlockView.keysFor(block.columns);
    final columns = [
      for (final (i, c) in block.columns.indexed)
        if (c != null && ProfileBlockView.shows(c, own: options.own))
          ProfileBlockView(key: keys[i], block: c, options: options),
    ];
    if (columns.length < 2) return columns.firstOrNull ?? const SizedBox();
    return DerivedLayoutBuilder<bool>(
      derive: (constraints) => constraints.maxWidth >= _sideBySideFrom,
      builder: (context, sideBySide) => Flex(
        direction: sideBySide ? Axis.horizontal : Axis.vertical,
        crossAxisAlignment: sideBySide
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.stretch,
        children: [
          for (final (i, column) in columns.indexed) ...[
            if (i > 0)
              SizedBox(
                width: options.rails.columnGap,
                height: options.rails.blockGap,
              ),
            // One wrapper in both directions, so turning the phone never remounts a column.
            Flexible(
              key: column.key,
              flex: sideBySide ? 1 : 0,
              fit: FlexFit.tight,
              // Rows scroll past their column edge; side by side they would overlap.
              child: ClipRect(
                clipBehavior: sideBySide ? Clip.hardEdge : Clip.none,
                child: column,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
