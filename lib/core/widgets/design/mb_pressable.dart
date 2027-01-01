import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/widgets/focus_ring.dart';

class MbPressable extends StatefulWidget {
  /// On the button itself, or a screen that uses Space, like the discovery queue, takes it away.
  /// The second half makes a held key one press, where the default repeats it.
  static const shortcuts = <ShortcutActivator, Intent>{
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

  final VoidCallback? onPressed;
  final bool busy;
  final Color fill;
  final double ringInset;
  final BorderRadius borderRadius;
  final Widget child;

  const MbPressable({
    super.key,
    required this.onPressed,
    required this.busy,
    required this.fill,
    this.ringInset = 0,
    this.borderRadius = const BorderRadius.all(
      Radius.circular(AppConstants.pillRadius),
    ),
    required this.child,
  });

  @override
  State<MbPressable> createState() => _MbPressableState();
}

class _MbPressableState extends State<MbPressable> {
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
    shortcuts: MbPressable.shortcuts,
    actions: _actions,
    onShowFocusHighlight: (focused) => setState(() => _focused = focused),
    child: MbTappable(
      onTap: _onPressed,
      pressedScale: 0.975,
      child: FocusRing(
        visible: _focused,
        borderRadius: widget.borderRadius,
        fill: widget.fill,
        inset: widget.ringInset,
        child: widget.child,
      ),
    ),
  );
}
