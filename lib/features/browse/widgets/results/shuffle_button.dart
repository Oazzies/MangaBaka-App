import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/lucide_icon.dart';

class ShuffleButton extends StatefulWidget {
  /// Null while the list is not random.
  final VoidCallback? onPressed;

  const ShuffleButton({super.key, required this.onPressed});

  @override
  State<ShuffleButton> createState() => _ShuffleButtonState();
}

class _ShuffleButtonState extends State<ShuffleButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _roll = AnimationController(
    vsync: this,
    duration: AppMotion.slow,
  );
  late final CurvedAnimation _turns = CurvedAnimation(
    parent: _roll,
    curve: AppMotion.emphasized,
  );

  @override
  void dispose() {
    _turns.dispose();
    _roll.dispose();
    super.dispose();
  }

  void _press() {
    if (!MediaQuery.disableAnimationsOf(context)) _roll.forward(from: 0);
    widget.onPressed!();
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: LocalizationService().translate('random_shuffle'),
    color: context.colors.text,
    disabledColor: context.colors.textMuted.withValues(alpha: 0.5),
    onPressed: widget.onPressed == null ? null : _press,
    icon: RotationTransition(
      turns: _turns,
      child: const MbLucideIcon(LucideGlyph.dices, size: 22),
    ),
  );
}
