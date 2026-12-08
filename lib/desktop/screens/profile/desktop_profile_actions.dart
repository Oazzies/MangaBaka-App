import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/navigation/external_links.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/profile/screens/public_profile_screen.dart';

/// Beside your name on the desktop profile.
class DesktopProfileActions extends StatelessWidget {
  final VoidCallback onLogout;

  const DesktopProfileActions({super.key, required this.onLogout});

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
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
