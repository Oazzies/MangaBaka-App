import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';
import 'package:mangabaka_app/core/widgets/design/mb_refresh_indicator.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/features/profile/controllers/public_profile_controller.dart';
import 'package:mangabaka_app/features/profile/models/profile_details.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_blocks_view.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_header.dart';

/// A profile page on a phone, portrait or landscape: header, then the owner's blocks.
class PublicProfileBody extends StatelessWidget {
  final PublicProfileController controller;

  /// Shown in the header until the page loads, so the header never jumps.
  final ProfileUser placeholder;
  final ProfileBlockOptions options;
  final ValueChanged<ProfileUser>? onOpenStacks;

  const PublicProfileBody({
    super.key,
    required this.controller,
    required this.placeholder,
    required this.options,
    this.onOpenStacks,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (controller.notFound) {
          return PublicProfileMessage(
            message: LocalizationService().translate('profile_not_found'),
          );
        }
        final view = controller.view;
        final user = view?.user ?? placeholder;
        final error = controller.error;
        final openStacks = onOpenStacks;
        return MbRefreshIndicator(
          onRefresh: () => _refresh(context),
          child: WidgetUtils.responsiveConstraint(
            ListView(
              padding: const EdgeInsets.only(top: 16, bottom: 48),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppConstants.horizontalPadding,
                  ),
                  child: ProfileHeader(
                    user: user,
                    details: view?.details,
                    bioImageBuilder: options.imageBuilder,
                    actions: openStacks == null || user.username.isEmpty
                        ? null
                        : MbPill(
                            label: LocalizationService().translate('stacks'),
                            icon: Icons.layers_rounded,
                            onTap: () => openStacks(user),
                          ),
                  ),
                ),
                const SizedBox(height: 28),
                if (view != null)
                  ProfileBlocksView(blocks: view.blocks, options: options)
                else if (error != null)
                  PublicProfileMessage(
                    message: ErrorMessages.describe(error),
                    onRetry: controller.load,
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
      },
    );
  }

  /// With the page already showing, a failed refresh keeps it and says so instead.
  Future<void> _refresh(BuildContext context) async {
    final loaded = controller.view != null;
    await controller.load();
    final error = controller.error;
    if (loaded && error != null && context.mounted) {
      AppSnackBar.show(context, ErrorMessages.describe(error), isError: true);
    }
  }
}

class PublicProfileMessage extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const PublicProfileMessage({super.key, required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTypography.sans(
                color: context.colors.textMuted,
                fontSize: 15,
              ),
            ),
            if (onRetry != null)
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
