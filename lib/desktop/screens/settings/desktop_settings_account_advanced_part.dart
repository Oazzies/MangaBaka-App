part of 'desktop_settings_screen.dart';

extension _DesktopSettingsAccountAdvanced on DesktopSettingsScreenState {
  Widget _buildAccount(LocalizationService l10n) {
    return DesktopCard(
      showBorder: false,
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          DesktopSettingRow(
            icon: Icons.manage_accounts_outlined,
            title: l10n.translate('account_settings'),
            control: DesktopIconButton(
              icon: Icons.open_in_new_rounded,
              tooltip: l10n.translate('account_settings'),
              filled: true,
              onPressed: () =>
                  ExternalLinks.openString('https://mangabaka.org/my/settings/profile'),
            ),
          ),
          const Divider(height: 24),
          DesktopSettingRow(
            icon: Icons.logout_outlined,
            title: l10n.translate('logout'),
            control: DesktopIconButton(
              icon: Icons.logout_rounded,
              tooltip: l10n.translate('logout'),
              color: context.colors.error,
              filled: true,
              onPressed: () async {
                final confirmed =
                    await LogoutDialog.showLogoutConfirmationDialog(
                      context,
                      waitingEdits: getIt<LibraryService>().waitingEdits,
                    );
                if (confirmed != true) return;
                try {
                  await _auth.logout();
                } on AppException {
                  // logout() logs the cause and wraps it in AuthException.
                  if (mounted) {
                    AppSnackBar.show(
                      context,
                      LocalizationService().translate('logout_failed'),
                      isError: true,
                    );
                  }
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdvanced(LocalizationService l10n) {
    return DesktopCard(
      showBorder: false,
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          DesktopSettingRow(
            icon: Icons.restart_alt_rounded,
            title: l10n.translate('redo_onboarding'),
            control: DesktopIconButton(
              icon: Icons.restart_alt_rounded,
              tooltip: l10n.translate('redo_onboarding'),
              filled: true,
              onPressed: () => Navigator.of(context, rootNavigator: true).push(
                MaterialPageRoute(
                  builder: (_) => const OnboardingScreen(isRedoing: true),
                ),
              ),
            ),
          ),
          const Divider(height: 24),
          DesktopSettingRow(
            icon: Icons.list_alt,
            title: l10n.translate('logs'),
            control: DesktopIconButton(
              icon: Icons.arrow_forward_rounded,
              tooltip: l10n.translate('logs'),
              filled: true,
              onPressed: () => _select(_Category.logs),
            ),
          ),
          const Divider(height: 24),
          DesktopSettingRow(
            icon: Icons.system_update_rounded,
            title: l10n.translate('trigger_update_widget'),
            subtitle: l10n.translate('trigger_update_widget_subtitle'),
            control: DesktopIconButton(
              icon: Icons.play_arrow_rounded,
              tooltip: l10n.translate('trigger_update_widget'),
              filled: true,
              onPressed: () =>
                  UpdateDialog.show(context, SettingsCategories.debugRelease),
            ),
          ),
          const Divider(height: 24),
          DesktopSettingRow(
            icon: Icons.notifications_active_outlined,
            title: l10n.translate('preview_toasts'),
            control: DesktopIconButton(
              icon: Icons.play_arrow_rounded,
              tooltip: l10n.translate('preview_toasts'),
              filled: true,
              onPressed: () => showToastPreviewPicker(context),
            ),
          ),
          const Divider(height: 24),
          DesktopSettingRow(
            icon: Icons.web_asset_rounded,
            title: l10n.translate('preview_dialogs'),
            control: DesktopIconButton(
              icon: Icons.play_arrow_rounded,
              tooltip: l10n.translate('preview_dialogs'),
              filled: true,
              onPressed: () => showDialogPreviewPicker(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTranslationCredits(LocalizationService l10n) {
    final languages = l10n.getLanguages();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final lang in languages) ...[
          DesktopCard(
            showBorder: false,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      lang['name'] as String,
                      style: AppTypography.display(
                        color: context.colors.text,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '(${lang['code']})',
                      style: AppTypography.sans(
                        color: context.colors.textMuted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    for (final t in (lang['translators'] as List<String>))
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: context.colors.surfaceRaised,
                          borderRadius: BorderRadius.circular(
                            AppConstants.pillRadius,
                          ),
                        ),
                        child: Text(
                          t,
                          style: AppTypography.sans(
                            color: context.colors.text,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
      ],
    );
  }
}
