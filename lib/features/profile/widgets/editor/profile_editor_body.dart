import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_block_rails.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/profile_banner_editor.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/profile_bio_editor.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/profile_edit_gate.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/profile_editor_actions.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/profile_layout_editor.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/profile_links_editor.dart';

/// Profile and Layout as tabs when narrow, side by side when there is room.
class ProfileEditorBody extends StatelessWidget {
  static const double _splitWidth = 840;
  static const double _profileColumnWidth = 440;

  final ProfileEditorActions actions;
  final TabController tabs;
  final bool showErrors;
  final double gutter;
  final ProfileBlockRails rails;

  const ProfileEditorBody({
    super.key,
    required this.actions,
    required this.tabs,
    required this.showErrors,
    this.gutter = 16,
    this.rails = const PhoneProfileBlockRails(),
  });

  @override
  Widget build(BuildContext context) {
    final controller = actions.controller;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (controller.loading) return const Center(child: MbSpinner());
        final error = controller.loadError;
        if (error != null) {
          return _LoadError(error: error, onRetry: controller.load);
        }
        return DerivedLayoutBuilder<bool>(
          derive: (constraints) => constraints.maxWidth >= _splitWidth,
          builder: (context, split) =>
              split ? _split(context) : _tabbed(context),
        );
      },
    );
  }

  Widget _profilePane(EdgeInsets padding) => SingleChildScrollView(
    padding: padding,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProfileBannerEditor(controller: actions.controller, actions: actions),
        ProfileBioEditor(controller: actions.controller.bio),
        ProfileLinksEditor(
          controller: actions.controller,
          showErrors: showErrors,
        ),
      ],
    ),
  );

  Widget _layout(EdgeInsets padding) => ProfileLayoutEditor(
    actions: actions,
    showErrors: showErrors,
    rails: rails,
    padding: padding,
  );

  Widget _tabbed(BuildContext context) {
    final c = context.colors;
    final l10n = LocalizationService();
    final pad = EdgeInsets.fromLTRB(gutter, 0, gutter, 32);
    return Column(
      children: [
        TabBar(
          controller: tabs,
          labelColor: c.text,
          unselectedLabelColor: c.textMuted,
          indicatorColor: c.accent,
          dividerColor: c.border,
          tabs: [
            Tab(text: l10n.translate('profile_edit_tab_profile')),
            Tab(text: l10n.translate('profile_edit_tab_layout')),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: tabs,
            children: [_profilePane(pad), _layout(pad.copyWith(top: 12))],
          ),
        ),
      ],
    );
  }

  Widget _split(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: _profileColumnWidth + gutter,
        child: _profilePane(EdgeInsets.fromLTRB(gutter, 0, 12, 32)),
      ),
      VerticalDivider(width: 1, color: context.colors.border),
      Expanded(child: _layout(EdgeInsets.fromLTRB(12, 18, gutter, 32))),
    ],
  );
}

class _LoadError extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;

  const _LoadError({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              profileEditErrorMessage(error, l10n),
              textAlign: TextAlign.center,
              style: AppTypography.sans(color: context.colors.textMuted),
            ),
            TextButton(
              onPressed: onRetry,
              child: Text(l10n.translate('retry')),
            ),
          ],
        ),
      ),
    );
  }
}
