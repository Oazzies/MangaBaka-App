import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/navigation/external_links.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/profile/controllers/profile_header_controller.dart';
import 'package:mangabaka_app/features/profile/screens/profile_editor_screen.dart';
import 'package:mangabaka_app/features/profile/screens/public_profile_screen.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';

/// Beside your name on the desktop profile.
class DesktopProfileActions extends StatelessWidget {
  final VoidCallback onLogout;

  /// Shows what the editor saved as soon as it closes.
  final ProfileHeaderController header;

  const DesktopProfileActions({
    super.key,
    required this.onLogout,
    required this.header,
  });

  Future<void> _edit(BuildContext context) async {
    final saved = await ProfileEditorScreen.openGated(
      context,
      getIt<ProfileAuthService>(),
    );
    if (saved != null) header.show(saved);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        DesktopPillButton(
          label: l10n.translate('profile_edit'),
          icon: Icons.edit_rounded,
          onPressed: () => _edit(context),
        ),
        DesktopPillButton(
          label: l10n.translate('profile_view_public'),
          icon: Icons.public_rounded,
          onPressed: () => PublicProfileScreen.openMine(context),
        ),
        DesktopPillButton(
          label: l10n.translate('account_settings'),
          icon: Icons.open_in_new_rounded,
          onPressed: () => ExternalLinks.openString(
            'https://mangabaka.org/my/settings/profile',
          ),
        ),
        DesktopIconButton(
          icon: Icons.logout_rounded,
          filled: true,
          color: context.colors.error,
          tooltip: l10n.translate('logout'),
          onPressed: onLogout,
        ),
      ],
    );
  }
}
