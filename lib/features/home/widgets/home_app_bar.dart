import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/features/navigation/widgets/nav_rail_scope.dart';
import 'package:mangabaka_app/features/navigation/widgets/settings_app_bar_button.dart';

/// Home carries the app's logo and name where the other tabs carry their title.
class HomeAppBar extends StatelessWidget implements PreferredSizeWidget {
  final VoidCallback onCustomize;

  const HomeAppBar({super.key, required this.onCustomize});

  static const double _logoSize = 34;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) => WidgetUtils.responsiveConstraint(
    AppBar(
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      automaticallyImplyLeading: false,
      titleSpacing: AppConstants.horizontalPadding,
      title: Row(
        children: [
          // The rail beside a wide screen shows the logo right next to this.
          if (!NavRailScope.isPresent(context)) ...[
            Image.asset(
              'assets/mangabaka512.png',
              width: _logoSize,
              height: _logoSize,
              cacheWidth: 144,
              excludeFromSemantics: true,
            ),
            const SizedBox(width: 10),
          ],
          Flexible(
            child: Text(
              AppConstants.appName.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.display(
                color: context.colors.text,
                fontSize: 20,
              ),
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: LocalizationService().translate('home_customize'),
          icon: Icon(Icons.tune_rounded, color: context.colors.text),
          onPressed: onCustomize,
        ),
        const SettingsAppBarButton(),
        const SizedBox(width: 4),
      ],
    ),
  );
}
