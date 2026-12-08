part of 'desktop_profile_screen.dart';

class _IdentityCard extends StatelessWidget {
  final MbProfile profile;
  final ProfileHeaderController header;
  final VoidCallback onLogout;

  const _IdentityCard({
    required this.profile,
    required this.header,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    return DesktopCard(
      showBorder: false,
      padding: EdgeInsets.zero,
      child: ListenableBuilder(
        listenable: header,
        builder: (context, _) => ProfileHeader(
          user: ProfileUser.fromSession(profile),
          details: header.details,
          badges: header.badges,
          role: profile.role,
          cardRadius: DesktopTokens.panelRadius,
          actions: Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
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
          ),
        ),
      ),
    );
  }
}

class _OverviewRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _OverviewRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Icon(icon, size: 18, color: context.colors.textMuted),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              label.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.displayLabel(
                color: context.colors.textMuted,
                fontSize: 11.5,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            maxLines: 1,
            style: AppTypography.display(
              color: context.colors.text,
              fontSize: 22,
            ),
          ),
        ],
      ),
    );
  }
}

class _StandoutCard extends StatelessWidget {
  final LibraryEntryWithSeries entry;
  final String label;
  final IconData icon;
  final String value;

  const _StandoutCard({
    required this.entry,
    required this.label,
    required this.icon,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final series = DbToApiMapper.seriesFromDb(entry.series);
    return DesktopHoverSurface(
      onTap: () => openSeriesDetail(context, series, heroTag: 'standout'),
      idleColor: context.colors.surface,
      hoverColor: context.colors.surfaceRaised,
      borderRadius: BorderRadius.circular(DesktopTokens.panelRadius),
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: WidgetUtils.networkImage(
              url: series.coverUrl,
              blurred: WidgetUtils.isRatingBlurred(series.contentRating),
              width: 72,
              height: 108,
              memCacheWidth: 160,
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 16, color: context.colors.star),
                    const SizedBox(width: 6),
                    Text(
                      label.toUpperCase(),
                      style: AppTypography.displayLabel(
                        color: context.colors.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  series.getDisplayTitle(
                    SettingsManager().defaultTitleLanguage,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.display(
                    color: context.colors.text,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  value,
                  style: AppTypography.sans(
                    color: context.colors.accent,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
