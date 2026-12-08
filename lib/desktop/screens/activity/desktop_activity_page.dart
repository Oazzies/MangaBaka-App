import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/activity/controllers/activity_feed_controller.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_feed_view.dart';

class DesktopActivityPage extends StatelessWidget {
  final ActivityFeedController controller;

  /// Defaults to plain "Activity", for your own feed.
  final String? title;

  const DesktopActivityPage({super.key, required this.controller, this.title});

  @override
  Widget build(BuildContext context) {
    final navigator = Navigator.of(context);
    return Scaffold(
      backgroundColor: context.colors.background,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DesktopPageHeader(
            leading: navigator.canPop()
                ? DesktopIconButton(
                    icon: Icons.arrow_back_rounded,
                    onPressed: navigator.maybePop,
                  )
                : null,
            title: title ?? LocalizationService().translate('activity'),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: DesktopTokens.maxPageWidth,
                ),
                child: ActivityFeedView(
                  controller: controller,
                  padding: DesktopTokens.pagePadding,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
