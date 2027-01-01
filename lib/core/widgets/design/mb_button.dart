import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/core/widgets/focus_ring.dart';

class MbPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  final IconData? trailingIcon;
  final bool expand;
  final bool busy;

  const MbPrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.trailingIcon,
    this.expand = true,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = onPressed != null && !busy
        ? context.colors.accent
        : context.colors.accent.withValues(alpha: 0.35);

    final row = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (busy)
          MbSpinner(size: 16, strokeWidth: 2, color: context.colors.onAccent)
        else if (icon != null)
          Icon(icon, size: 18, color: context.colors.onAccent),
        if (busy || icon != null) const SizedBox(width: 10),
        Flexible(
          child: Text(
            label.toUpperCase(),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            style: AppTypography.display(
              color: context.colors.onAccent,
              fontSize: 15,
            ),
          ),
        ),
        if (trailingIcon != null) ...[
          const SizedBox(width: 10),
          Icon(trailingIcon, size: 18, color: context.colors.onAccent),
        ],
      ],
    );

    return _Pressable(
      onPressed: onPressed,
      busy: busy,
      fill: bg,
      ringInset: 3,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        curve: AppMotion.emphasized,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppConstants.pillRadius),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
        child: row,
      ),
    );
  }
}

class MbSecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;

  /// Switched off for a moment: unlike without [onPressed], the keyboard stays on it.
  final bool busy;

  const MbSecondaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.expand = true,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = onPressed != null && !busy
        ? context.colors.text
        : context.colors.text.withValues(alpha: 0.38);
    final bg = context.colors.surfaceRaised;
    return _Pressable(
      onPressed: onPressed,
      busy: busy,
      fill: bg,
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppConstants.pillRadius),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: foreground),
              const SizedBox(width: 10),
            ],
            Flexible(
              child: Text(
                label.toUpperCase(),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: AppTypography.display(
                  color: foreground,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pressable extends StatefulWidget {
  final VoidCallback? onPressed;
  final bool busy;
  final Color fill;
  final double ringInset;
  final Widget child;

  const _Pressable({
    required this.onPressed,
    required this.busy,
    required this.fill,
    this.ringInset = 0,
    required this.child,
  });

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  /// On the button itself, or a screen that uses Space, like the discovery queue, takes it away.
  /// The second half makes a held key one press, where the default repeats it.
  static const _shortcuts = <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.enter, includeRepeats: false):
        ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.numpadEnter, includeRepeats: false):
        ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.space, includeRepeats: false):
        ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.enter): DoNothingIntent(),
    SingleActivator(LogicalKeyboardKey.numpadEnter): DoNothingIntent(),
    SingleActivator(LogicalKeyboardKey.space): DoNothingIntent(),
  };

  bool _focused = false;

  VoidCallback? get _onPressed => widget.busy ? null : widget.onPressed;

  late final _actions = <Type, Action<Intent>>{
    ActivateIntent: CallbackAction<ActivateIntent>(
      onInvoke: (_) {
        _onPressed?.call();
        return null;
      },
    ),
  };

  @override
  Widget build(BuildContext context) => FocusableActionDetector(
    // While busy it stays focused, so Enter can try again after a failure.
    enabled: widget.onPressed != null || widget.busy,
    shortcuts: _shortcuts,
    actions: _actions,
    onShowFocusHighlight: (focused) => setState(() => _focused = focused),
    child: MbTappable(
      onTap: _onPressed,
      pressedScale: 0.975,
      child: FocusRing(
        visible: _focused,
        borderRadius: BorderRadius.circular(AppConstants.pillRadius),
        fill: widget.fill,
        inset: widget.ringInset,
        child: widget.child,
      ),
    ),
  );
}
