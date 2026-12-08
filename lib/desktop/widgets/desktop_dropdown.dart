import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:flutter/services.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_dropdown_row.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_menu_route.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_pressable.dart';

part 'desktop_dropdown_overlay_part.dart';

class DesktopDropdownItem<T> {
  final T value;
  final String label;
  final IconData? icon;
  final Color? iconColor;
  final Widget? leading;
  final Widget? trailing;

  const DesktopDropdownItem({
    required this.value,
    required this.label,
    this.icon,
    this.iconColor,
    this.leading,
    this.trailing,
  });
}

class DesktopDropdown<T> extends StatefulWidget {
  final String? label;
  final String valueLabel;
  final IconData? icon;
  final Widget? leading;
  final List<DesktopDropdownItem<T>> items;
  final T? selected;
  final ValueChanged<T> onSelected;

  final Color? backgroundColor;

  final Color? foregroundColor;

  final Color? menuBackgroundColor;

  final BoxBorder? border;

  final double? width;

  final double minWidth;

  final EdgeInsetsGeometry padding;
  final double radius;

  final bool badgeMenu;

  const DesktopDropdown({
    super.key,
    this.label,
    required this.valueLabel,
    this.icon,
    this.leading,
    required this.items,
    required this.selected,
    required this.onSelected,
    this.backgroundColor,
    this.menuBackgroundColor,
    this.foregroundColor,
    this.border,
    this.width,
    this.minWidth = 160,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    this.radius = AppConstants.pillRadius,
    this.badgeMenu = false,
  });

  @override
  State<DesktopDropdown<T>> createState() => _DesktopDropdownState<T>();
}

class _DesktopDropdownState<T> extends State<DesktopDropdown<T>> {
  DesktopMenuRoute? _route;
  final FocusNode _focusNode = FocusNode(debugLabel: 'DesktopDropdown');

  bool get _isOpen => _route != null;

  @override
  void dispose() {
    final route = _route;
    // The navigator is locked while this tree is torn down; the route also sees a null anchor.
    if (route != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => route.close());
    }
    _focusNode.dispose();
    super.dispose();
  }

  void _toggleMenu() {
    if (_isOpen) {
      _route?.close();
    } else {
      _openMenu();
    }
  }

  Rect? _anchor() {
    if (!mounted) return null;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  void _openMenu() {
    final navigator = Navigator.maybeOf(context, rootNavigator: true);
    if (_isOpen || navigator == null || _anchor() == null) return;
    final fromKeyboard = _focusNode.hasPrimaryFocus;

    final route = DesktopMenuRoute(
      anchor: _anchor,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      builder: (menuContext, rect) {
        final screen = MediaQuery.sizeOf(menuContext);
        final spaceBelow = screen.height - rect.bottom;
        return _DesktopDropdownOverlay<T>(
          targetSize: rect.size,
          targetRect: rect,
          openUpward: spaceBelow < 220 && rect.top > spaceBelow,
          items: widget.items,
          selected: widget.selected,
          backgroundColor:
              widget.menuBackgroundColor ?? menuContext.colors.surface,
          minWidth: widget.minWidth,
          badgeMenu: widget.badgeMenu,
          focusItem: fromKeyboard,
          onSelected: (val) {
            _route?.close();
            widget.onSelected(val);
          },
        );
      },
    );
    setState(() => _route = route);
    navigator.push(route).whenComplete(() {
      if (!identical(_route, route)) return;
      if (mounted) {
        setState(() => _route = null);
      } else {
        _route = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bg = widget.backgroundColor ?? context.colors.surfaceRaised;
    final fg = widget.foregroundColor ?? context.colors.text;
    final hoverBg =
        Color.lerp(bg, context.colors.border, 0.45) ?? context.colors.border;

    final displayText = (widget.label != null && widget.label!.isNotEmpty)
        ? '${widget.label} · ${widget.valueLabel}'
        : widget.valueLabel;

    final Widget content = DesktopPressable(
      focusNode: _focusNode,
      onTap: _toggleMenu,
      borderRadius: BorderRadius.circular(widget.radius),
      ringFill: bg,
      semanticLabel: displayText,
      expanded: _isOpen,
      builder: (context, hovered, _) => AnimatedContainer(
        duration: AppMotion.fast,
        curve: AppMotion.emphasized,
        padding: widget.padding,
        decoration: BoxDecoration(
          color: _isOpen
              ? (widget.backgroundColor != null ? bg : context.colors.border)
              : (hovered ? hoverBg : bg),
          borderRadius: BorderRadius.circular(widget.radius),
          border: widget.border,
        ),
        child: Row(
          mainAxisSize: widget.width != null
              ? MainAxisSize.max
              : MainAxisSize.min,
          children: [
            if (widget.leading != null) ...[
              widget.leading!,
              const SizedBox(width: 8),
            ] else if (widget.icon != null) ...[
              Icon(widget.icon, size: 17, color: fg),
              const SizedBox(width: 8),
            ],
            if (widget.width != null)
              Expanded(
                child: Text(
                  displayText.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.display(color: fg, fontSize: 12.5),
                ),
              )
            else
              Flexible(
                child: Text(
                  displayText.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.display(color: fg, fontSize: 12.5),
                ),
              ),
            const SizedBox(width: 8),
            AnimatedRotation(
              turns: _isOpen ? 0.5 : 0.0,
              duration: AppMotion.fast,
              curve: AppMotion.emphasized,
              child: Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );

    if (widget.width != null) {
      return SizedBox(width: widget.width, child: content);
    }

    return content;
  }
}
