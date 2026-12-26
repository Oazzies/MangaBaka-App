import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/mb_reveal.dart';

/// Unfolds with what went wrong and folds away again once [text] is null.
class TransferNotice extends StatelessWidget {
  final String? text;
  final EdgeInsetsGeometry padding;

  const TransferNotice({
    super.key,
    required this.text,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MbReveal(
      child: text == null
          ? null
          : Padding(
              padding: padding,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.error.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppConstants.cardRadius),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline_rounded, color: c.error, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        text!,
                        style: AppTypography.sans(color: c.text, fontSize: 14),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
