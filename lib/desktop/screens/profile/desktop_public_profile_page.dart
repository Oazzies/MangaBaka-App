import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/screens/profile/desktop_profile_block_rails.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/profile/controllers/public_profile_controller.dart';
import 'package:mangabaka_app/features/profile/models/profile_details.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_blocks_view.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_header.dart';

/// A profile page pushed into the shell's content area: header card, then the owner's blocks.
class DesktopPublicProfilePage extends StatelessWidget {
  final PublicProfileController controller;
  final ProfileUser placeholder;
  final bool own;
  final VoidCallback onOpenActivity;
  final ValueChanged<ProfileUser> onOpenStacks;

  const DesktopPublicProfilePage({
    super.key,
    required this.controller,
    required this.placeholder,
    required this.own,
    required this.onOpenActivity,
    required this.onOpenStacks,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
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
            title: l10n.translate('profile'),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) => controller.notFound
                  ? DesktopEmptyState(
                      icon: Icons.person_off_outlined,
                      message: l10n.translate('profile_not_found'),
                    )
                  : _page(context, l10n),
            ),
          ),
        ],
      ),
    );
  }

  Widget _page(BuildContext context, LocalizationService l10n) {
    final view = controller.view;
    final user = view?.user ?? placeholder;
    final error = controller.error;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: DesktopTokens.maxPageWidth),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            DesktopTokens.pagePadding,
            0,
            DesktopTokens.pagePadding,
            48,
          ),
          children: [
            DesktopCard(
              showBorder: false,
              padding: EdgeInsets.zero,
              child: ProfileHeader(
                user: user,
                details: view?.details,
                cardRadius: DesktopTokens.panelRadius,
                actions: user.username.isEmpty
                    ? null
                    : DesktopPillButton(
                        label: l10n.translate('stacks'),
                        icon: Icons.layers_rounded,
                        onPressed: () => onOpenStacks(user),
                      ),
              ),
            ),
            const SizedBox(height: DesktopTokens.sectionGap),
            if (view != null)
              ProfileBlocksView(
                blocks: view.blocks,
                options: ProfileBlockOptions(
                  rails: const DesktopProfileBlockRails(),
                  own: own,
                  onOpenActivity: onOpenActivity,
                ),
              )
            else if (error != null)
              DesktopEmptyState(
                icon: Icons.error_outline_rounded,
                message: ErrorMessages.describe(error, l10n),
                action: DesktopPillButton(
                  label: l10n.translate('retry'),
                  onPressed: controller.load,
                ),
              )
            else
              const Padding(
                padding: EdgeInsets.only(top: 32),
                child: Center(child: MbSpinner()),
              ),
          ],
        ),
      ),
    );
  }
}
