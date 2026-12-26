import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_screen_header.dart';
import 'package:mangabaka_app/core/widgets/mb_drawer.dart';

/// [mbScreenAppBar] with room for the handle and a close button while inside a drawer, so the same
/// screen can also stand on its own.
PreferredSizeWidget mbDrawerAppBar(
  BuildContext context, {
  required String title,
  List<Widget> actions = const [],
  VoidCallback? onBack,
  bool canLeave = true,
  PreferredSizeWidget? bottom,
}) {
  if (!MbDrawer.isInside(context)) {
    return mbScreenAppBar(
      title: title,
      actions: actions,
      onBack: onBack,
      bottom: bottom,
    );
  }
  return AppBar(
    primary: false,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    scrolledUnderElevation: 0,
    centerTitle: true,
    automaticallyImplyLeading: false,
    titleSpacing: 0,
    toolbarHeight: MbDrawer.isDialog(context) ? kToolbarHeight : 64,
    leading: !canLeave
        ? null
        : IconButton(
            tooltip: LocalizationService().translate(
              onBack == null ? 'close' : 'back',
            ),
            icon: Icon(
              onBack == null ? Icons.close_rounded : Icons.arrow_back_rounded,
              color: context.colors.text,
            ),
            onPressed: onBack ?? () => Navigator.of(context).maybePop(),
          ),
    title: Text(
      title.toUpperCase(),
      overflow: TextOverflow.ellipsis,
      style: AppTypography.display(fontSize: 20),
    ),
    actions: actions,
    bottom: bottom,
  );
}
