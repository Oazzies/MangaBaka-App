import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';

class ShortcutSection extends StatelessWidget {
  final String header;

  /// Between the header and the buttons.
  final Widget? picker;
  final List<Widget> buttons;
  final double buttonHeight;

  /// How many buttons stand side by side in a given width.
  final int Function(double width) columnsFor;

  static const double _gap = 8;

  const ShortcutSection({
    super.key,
    required this.header,
    this.picker,
    required this.buttons,
    required this.buttonHeight,
    required this.columnsFor,
  });

  static double _textScale(BuildContext context) =>
      math.max(1, MediaQuery.textScalerOf(context).scale(100) / 100);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          header.toUpperCase(),
          style: AppTypography.display(
            color: context.colors.text,
            fontSize: 22,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 12),
        if (picker case final picker?) ...[picker, const SizedBox(height: 12)],
        DerivedLayoutBuilder<int>(
          derive: (constraints) => columnsFor(constraints.maxWidth),
          builder: (context, columns) => Column(
            children: [
              for (var row = 0; row < buttons.length; row += columns) ...[
                if (row > 0) const SizedBox(height: _gap),
                SizedBox(
                  height: buttonHeight * _textScale(context),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = row; i < row + columns; i++) ...[
                        if (i > row) const SizedBox(width: _gap),
                        Expanded(
                          child: i < buttons.length
                              ? MbEntrance(index: i, child: buttons[i])
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}
