import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';

class BackToTopButton extends StatelessWidget {
  final VoidCallback onPressed;

  const BackToTopButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) => WidgetUtils.tooltip(
    message: LocalizationService().translate('back_to_top'),
    child: FloatingActionButton(
      onPressed: onPressed,
      backgroundColor: context.colors.accent,
      child: Icon(Icons.arrow_upward_rounded, color: context.colors.background),
    ),
  );
}
