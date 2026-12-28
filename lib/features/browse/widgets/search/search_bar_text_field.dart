import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/search/ghost_text_editing_controller.dart';
import 'package:mangabaka_app/features/browse/widgets/search/search_bar_controller.dart';
import 'package:mangabaka_app/features/browse/widgets/search/mb_search_bar_suffix.dart';

class SearchBarTextField extends StatelessWidget {
  final GhostTextEditingController textController;
  final FocusNode focusNode;
  final SearchBarController controller;
  final bool filtersActive;

  /// Defaults to the series search hint.
  final String? hint;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String> onChanged;
  final VoidCallback? onBackTap;
  final VoidCallback? onScanTap;
  final VoidCallback? onFilterTap;

  /// Null leaves the focus to the platform.
  final VoidCallback? onTapOutside;

  const SearchBarTextField({
    super.key,
    required this.textController,
    required this.focusNode,
    required this.controller,
    required this.filtersActive,
    this.hint,
    required this.onSubmitted,
    required this.onChanged,
    required this.onBackTap,
    required this.onScanTap,
    required this.onFilterTap,
    this.onTapOutside,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();

    // Kerning off so the ghost span lines up with the typed text instead of shifting on accept.
    const features = [FontFeature.disable('kern')];
    final baseStyle =
        Theme.of(context).textTheme.bodyLarge?.copyWith(
          color: context.colors.text,
          fontSize: 16,
          letterSpacing: 0,
          fontFeatures: features,
        ) ??
        TextStyle(
          color: context.colors.text,
          fontSize: 16,
          letterSpacing: 0,
          fontFeatures: features,
        );

    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppConstants.pillRadius),
      borderSide: BorderSide.none,
    );

    return TextField(
      controller: textController,
      focusNode: focusNode,
      style: baseStyle,
      textInputAction: TextInputAction.search,
      onChanged: controller.onTextChanged,
      onTapOutside: switch (onTapOutside) {
        final onTapOutside? => (_) => onTapOutside(),
        null => null,
      },
      onSubmitted: (text) {
        if (controller.resolveSubmission() != null) return;
        (onSubmitted ?? onChanged)(text);
      },
      decoration: InputDecoration(
        hintText: hint ?? l10n.translate('search_hint'),
        hintStyle: AppTypography.sans(
          color: context.colors.textMuted,
          fontSize: 16,
        ),
        prefixIcon: onBackTap == null
            ? Icon(Icons.search, color: context.colors.text)
            : IconButton(
                icon: Icon(
                  Icons.arrow_back_rounded,
                  color: context.colors.text,
                ),
                onPressed: () {
                  controller.clear();
                  onBackTap!();
                },
              ),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 48,
          minHeight: 48,
        ),
        suffixIcon: MBSearchBarSuffix(
          controllerText: textController.text,
          onClear: controller.clear,
          onScanTap: onScanTap,
          onFilterTap: onFilterTap,
          filtersActive: filtersActive,
        ),
        filled: true,
        fillColor: context.colors.surfaceRaised,
        border: border,
        enabledBorder: border,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.pillRadius),
          borderSide: BorderSide(color: context.colors.accent, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          vertical: 14,
          horizontal: 20,
        ),
      ),
    );
  }
}
