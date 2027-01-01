import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/latest_request.dart';
import 'package:mangabaka_app/features/stacks/models/stack_summary.dart';
import 'package:mangabaka_app/features/stacks/screens/my_stacks_screen.dart';
import 'package:mangabaka_app/features/stacks/services/stack_service.dart';
import 'package:mangabaka_app/features/stacks/widgets/stacks_grid.dart';

class MyStacksEntryCard extends StatefulWidget {
  final StackService service;

  /// Loads the stacks again each time this notifies.
  final Listenable changes;

  const MyStacksEntryCard({
    super.key,
    required this.service,
    required this.changes,
  });

  @override
  State<MyStacksEntryCard> createState() => _MyStacksEntryCardState();
}

class _MyStacksEntryCardState extends State<MyStacksEntryCard> {
  static const int _count = 12;

  List<StackSummary> _stacks = const [];
  final LatestRequest _request = LatestRequest();
  late final Listenable _changes = widget.changes;

  @override
  void initState() {
    super.initState();
    _changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    _changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final ticket = _request.begin();
    try {
      final found = (await widget.service.mine(limit: _count)).items;
      if (!mounted || !_request.isCurrent(ticket)) return;
      setState(() => _stacks = found);
    } catch (e) {
      LoggingService.logger.warning('Profile stacks rail failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    if (_stacks.isEmpty) return _LinkCard(l10n: l10n);
    return StacksRail(
      title: l10n.translate('stacks_my'),
      stacks: _stacks,
      showVisibility: true,
      gutter: 0,
      onViewAll: () => MyStacksScreen.open(context),
    );
  }
}

class _LinkCard extends StatelessWidget {
  final LocalizationService l10n;

  const _LinkCard({required this.l10n});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MbTappable(
      pressedScale: 0.98,
      onTap: () => MyStacksScreen.open(context),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(AppConstants.largeRadius),
        ),
        child: Row(
          children: [
            Icon(Icons.layers_rounded, size: 18, color: c.textMuted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.translate('stacks_my').toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.display(color: c.text, fontSize: 20),
              ),
            ),
            const SizedBox(width: 12),
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: c.accent,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.arrow_forward_rounded,
                size: 20,
                color: c.onAccent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
