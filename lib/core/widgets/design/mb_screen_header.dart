import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_skeleton.dart';

PreferredSizeWidget mbScreenAppBar({
  required String title,

  List<Widget> actions = const [],
  VoidCallback? onBack,
  PreferredSizeWidget? bottom,
  double fontSize = 20,
}) {
  return AppBar(
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    scrolledUnderElevation: 0,
    centerTitle: true,
    automaticallyImplyLeading: false,
    titleSpacing: 0,
    leading: Builder(
      builder: (context) => IconButton(
        icon: Icon(Icons.arrow_back_rounded, color: context.colors.text),
        onPressed: onBack ?? () => Navigator.of(context).maybePop(),
      ),
    ),
    title: Text(
      title.toUpperCase(),
      overflow: TextOverflow.ellipsis,
      style: AppTypography.display(fontSize: fontSize),
    ),
    actions: actions,
    bottom: bottom,
  );
}

class MbSectionHeader extends StatelessWidget {
  /// Null while the title itself is still loading.
  final String? title;
  final VoidCallback? onAction;
  final IconData actionIcon;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  const MbSectionHeader({
    super.key,
    required this.title,
    this.onAction,
    this.actionIcon = Icons.arrow_forward_rounded,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(
      AppConstants.horizontalPadding,
      0,
      AppConstants.horizontalPadding,
      12,
    ),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: title == null
                ? MbSkeleton.line(context, fontSize: 17, widthFactor: 0.5)
                : Text(
                    title!.toUpperCase(),
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.display(
                      color: context.colors.text,
                      fontSize: 17,
                    ),
                  ),
          ),
          ?trailing,
          if (onAction != null)
            IconButton(
              onPressed: onAction,
              visualDensity: VisualDensity.compact,
              icon: Icon(actionIcon, size: 20, color: context.colors.textMuted),
            ),
        ],
      ),
    );
  }
}
