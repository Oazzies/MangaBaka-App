import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/widgets/focus_ring.dart';

typedef DesktopPressableBuilder =
    Widget Function(BuildContext context, bool hovered, bool focused);

/// The one desktop tap target: hover, Tab focus with a ring, Enter and Space, and a button role.
class DesktopPressable extends StatefulWidget {
  final DesktopPressableBuilder builder;
  final VoidCallback? onTap;
  final VoidCallback? onSecondaryTap;
  final ValueChanged<bool>? onHover;
  final BorderRadius borderRadius;

  /// The colour under the ring, so it keeps its contrast on a filled control.
  final Color? ringFill;
  final bool showRing;

  /// Replaces the label the child's text would give; the child's own semantics are then dropped.
  final String? semanticLabel;
  final String? semanticValue;
  final bool? selected;
  final bool? toggled;
  final bool? expanded;
  final FocusNode? focusNode;
  final bool autofocus;

  const DesktopPressable({
    super.key,
    required this.builder,
    this.onTap,
    this.onSecondaryTap,
    this.onHover,
    this.borderRadius = BorderRadius.zero,
    this.ringFill,
    this.showRing = true,
    this.semanticLabel,
    this.semanticValue,
    this.selected,
    this.toggled,
    this.expanded,
    this.focusNode,
    this.autofocus = false,
  });

  @override
  State<DesktopPressable> createState() => _DesktopPressableState();
}

class _DesktopPressableState extends State<DesktopPressable> {
  bool _hovered = false;
  bool _focused = false;

  late final Map<Type, Action<Intent>> _actions = {
    ActivateIntent: CallbackAction<ActivateIntent>(
      onInvoke: (_) => _activate(),
    ),
    ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
      onInvoke: (_) => _activate(),
    ),
  };

  Object? _activate() {
    widget.onTap?.call();
    return null;
  }

  void _setHovered(bool value) {
    if (_hovered == value) return;
    setState(() => _hovered = value);
    widget.onHover?.call(value);
  }

  void _setFocused(bool value) {
    if (_focused != value) setState(() => _focused = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final built = widget.builder(context, _hovered, _focused);
    final content = widget.semanticLabel == null
        ? built
        : ExcludeSemantics(child: built);
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      selected: widget.selected,
      toggled: widget.toggled,
      expanded: widget.expanded,
      label: widget.semanticLabel,
      value: widget.semanticValue,
      child: FocusableActionDetector(
        enabled: enabled,
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        actions: _actions,
        mouseCursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onShowFocusHighlight: _setFocused,
        child: MouseRegion(
          onEnter: (_) => _setHovered(true),
          onExit: (_) => _setHovered(false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            onSecondaryTap: widget.onSecondaryTap,
            child: widget.showRing
                ? FocusRing(
                    visible: _focused,
                    borderRadius: widget.borderRadius,
                    fill: widget.ringFill,
                    child: content,
                  )
                : content,
          ),
        ),
      ),
    );
  }
}
