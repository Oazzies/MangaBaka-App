import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/features/library/models/waiting_edit.dart';
import 'package:mangabaka_app/features/library/services/edits/waiting_edits.dart';
import 'package:mangabaka_app/features/library/widgets/waiting/waiting_edits_button.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

/// Tells on any screen what became of a change that could not be sent right away.
class EditNotices extends StatefulWidget {
  final WaitingEdits edits;
  final Widget child;

  const EditNotices({super.key, required this.edits, required this.child});

  @override
  State<EditNotices> createState() => _EditNoticesState();
}

class _EditNoticesState extends State<EditNotices> {
  late final StreamSubscription<EditNotice> _notices;

  @override
  void initState() {
    super.initState();
    _notices = widget.edits.notices.listen(_show);
  }

  @override
  void dispose() {
    _notices.cancel();
    super.dispose();
  }

  void _show(EditNotice notice) {
    if (!mounted) return;
    final l10n = LocalizationService();
    switch (notice) {
      case EditSavedOnDevice(:final isSignedIn):
        AppSnackBar.show(
          context,
          l10n.translate('waiting_edit_saved'),
          detail: l10n.translate(
            isSignedIn
                ? 'waiting_edit_saved_detail'
                : 'waiting_edit_saved_signed_out',
          ),
          icon: WaitingEditsButton.icon,
          duration: const Duration(seconds: 4),
        );
      case EditRefused(:final series):
        AppSnackBar.show(
          context,
          l10n
              .translate('waiting_edit_refused')
              .replaceAll('{title}', namesOf(series)),
          detail: l10n.translate('waiting_edit_refused_detail'),
          isError: true,
          duration: const Duration(seconds: 6),
        );
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

String namesOf(List<Series> series) {
  const shown = 3;
  final language = SettingsManager().defaultTitleLanguage;
  return [
    for (final s in series.take(shown)) s.getDisplayTitle(language),
    if (series.length > shown) '+${series.length - shown}',
  ].join(', ');
}
