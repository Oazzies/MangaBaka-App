import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';

/// Folds [child] open from its top, and shut again once it is null. Only that is animated: a size
/// that follows the window changes at once.
class MbReveal extends StatefulWidget {
  final Widget? child;

  const MbReveal({super.key, required this.child});

  @override
  State<MbReveal> createState() => _MbRevealState();
}

class _MbRevealState extends State<MbReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _size;

  /// Stays up while it folds away.
  Widget? _shown;

  @override
  void initState() {
    super.initState();
    _shown = widget.child;
    _controller = AnimationController(
      vsync: this,
      duration: AppMotion.base,
      value: _shown == null ? 0 : 1,
    )..addStatusListener(_onStatus);
    _size = CurvedAnimation(
      parent: _controller,
      curve: AppMotion.enter,
      reverseCurve: AppMotion.exit,
    );
  }

  @override
  void didUpdateWidget(MbReveal old) {
    super.didUpdateWidget(old);
    if (widget.child case final child?) {
      _shown = child;
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status.isDismissed && _shown != null) setState(() => _shown = null);
  }

  @override
  void dispose() {
    _size.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => switch (_shown) {
    null => const SizedBox.shrink(),
    final child => SizeTransition(
      sizeFactor: _size,
      alignment: Alignment.topCenter,
      child: IgnorePointer(ignoring: widget.child == null, child: child),
    ),
  };
}
