import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/widgets/beside_or_below.dart';
import 'package:mangabaka_app/core/widgets/design/mb_skeleton.dart';
import 'package:mangabaka_app/core/widgets/fit_or_else.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_dropdown.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_pressable.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
export 'package:mangabaka_app/desktop/widgets/desktop_dropdown.dart';
export 'package:mangabaka_app/desktop/widgets/desktop_pressable.dart';
export 'package:mangabaka_app/desktop/widgets/desktop_surface_buttons.dart';

part 'desktop_surface_controls_part.dart';

class DesktopPageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;

  final Widget? leading;

  final EdgeInsetsGeometry padding;

  /// False when something at least [DesktopTokens.windowControlsClearance] wide, such as a
  /// trailing sidebar, already sits under the window controls.
  final bool reserveWindowControls;

  const DesktopPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.leading,
    this.padding = const EdgeInsets.fromLTRB(
      DesktopTokens.pagePadding,
      10,
      DesktopTokens.pagePadding,
      16,
    ),
    this.reserveWindowControls = true,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedPadding = padding.resolve(Directionality.of(context));
    final double additionalRight =
        DesktopLayout.isDesktopPlatform && reserveWindowControls
        ? (DesktopTokens.windowControlsClearance - resolvedPadding.right).clamp(
            0.0,
            double.infinity,
          )
        : 0.0;
    final effectivePadding = resolvedPadding.add(
      EdgeInsets.only(right: additionalRight),
    );

    final titleWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.display(
            color: context.colors.text,
            fontSize: 30,
            height: 1.1,
          ),
        ),
        if (subtitle != null && subtitle!.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            subtitle!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.sans(
              color: context.colors.textMuted,
              fontSize: 14,
            ),
          ),
        ],
      ],
    );

    final heading = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 12)],
        Expanded(child: titleWidget),
      ],
    );

    return Padding(
      padding: effectivePadding,
      child: actions.isEmpty
          ? heading
          : BesideOrBelow(
              minBodyWidth: 220,
              // Top-aligned: the actions line up with the window buttons.
              alignTop: true,
              body: heading,
              trailing: Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.end,
                children: actions,
              ),
            ),
    );
  }
}

class DesktopCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final bool showBorder;

  const DesktopCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.color,
    this.showBorder = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? context.colors.surface,
        borderRadius: BorderRadius.circular(DesktopTokens.panelRadius),
        border: showBorder ? Border.all(color: context.colors.border) : null,
      ),
      child: child,
    );
  }
}

class DesktopSectionTitle extends StatelessWidget {
  /// Null while the title itself is still loading.
  final String? title;
  final Widget? trailing;
  final double fontSize;
  final EdgeInsetsGeometry padding;

  const DesktopSectionTitle({
    super.key,
    required this.title,
    this.trailing,
    this.fontSize = 18,
    this.padding = const EdgeInsets.only(bottom: 14),
  });

  @override
  Widget build(BuildContext context) {
    final titleWidget = title == null
        ? SizedBox(
            width: 220,
            child: MbSkeleton.line(context, fontSize: fontSize),
          )
        : Text(
            title!.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.display(
              color: context.colors.text,
              fontSize: fontSize,
            ),
          );

    if (trailing == null) {
      return Padding(padding: padding, child: titleWidget);
    }

    return Padding(
      padding: padding,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [titleWidget, trailing!],
      ),
    );
  }
}

/// Ink splashes show only after a click commits, so on desktop the hover state is the affordance.
class DesktopHoverSurface extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onSecondaryTap;
  final bool selected;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry padding;

  final Color? idleColor;
  final Color? hoverColor;
  final Color? selectedColor;
  final String? tooltip;

  final String? semanticLabel;
  final String? semanticValue;
  final bool? toggled;
  final bool? expanded;

  const DesktopHoverSurface({
    super.key,
    required this.child,
    this.onTap,
    this.onSecondaryTap,
    this.selected = false,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
    this.padding = EdgeInsets.zero,
    this.idleColor,
    this.hoverColor,
    this.selectedColor,
    this.tooltip,
    this.semanticLabel,
    this.semanticValue,
    this.toggled,
    this.expanded,
  });

  @override
  Widget build(BuildContext context) {
    Widget surface = DesktopPressable(
      onTap: onTap,
      onSecondaryTap: onSecondaryTap,
      borderRadius: borderRadius,
      semanticLabel: semanticLabel,
      semanticValue: semanticValue,
      selected: selected ? true : null,
      toggled: toggled,
      expanded: expanded,
      ringFill: _fill(context, hovered: false),
      builder: (context, hovered, _) => AnimatedContainer(
        duration: AppMotion.fast,
        curve: AppMotion.emphasized,
        padding: padding,
        decoration: BoxDecoration(
          color: _fill(context, hovered: hovered),
          borderRadius: borderRadius,
        ),
        child: child,
      ),
    );

    if (tooltip != null &&
        tooltip!.isNotEmpty &&
        SettingsManager().showTooltips) {
      surface = Tooltip(message: tooltip!, child: surface);
    }
    return surface;
  }

  Color _fill(BuildContext context, {required bool hovered}) => selected
      ? (selectedColor ?? context.colors.surfaceRaised)
      : hovered
      ? (hoverColor ?? context.colors.surfaceRaised)
      : (idleColor ?? Colors.transparent);
}
