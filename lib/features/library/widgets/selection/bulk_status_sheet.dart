import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/adaptive_sheet.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/features/library/constants/library_screen_constants.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_change.dart';
import 'package:mangabaka_app/features/lists/widgets/no_tap_flash.dart';

/// The status every selected series moves to, or null when dismissed.
Future<BulkSetState?> showBulkStatusSheet(BuildContext context) =>
    showAdaptiveSheet<BulkSetState>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.colors.surface,
      constraints: const BoxConstraints(maxWidth: 440),
      builder: (_) => const SafeArea(child: BulkStatusChoice()),
    );

class BulkStatusChoice extends StatefulWidget {
  const BulkStatusChoice({super.key});

  @override
  State<BulkStatusChoice> createState() => _BulkStatusChoiceState();
}

class _BulkStatusChoiceState extends State<BulkStatusChoice> {
  final LocalizationService _l10n = LocalizationService();
  String? _state;
  late bool _chapters =
      SettingsManager().autoCompleteChapterProgress ==
      AutoCompleteProgressMode.always;
  late bool _volumes = _chapters;

  bool get _completed => _state == 'completed';

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = _state;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _l10n.translate('status').toUpperCase(),
            style: AppTypography.display(color: c.text, fontSize: 18),
          ),
          const SizedBox(height: 8),
          NoTapFlash(
            child: Column(
              children: [
                for (final tab in LibraryScreenConstants.tabs)
                  _stateTile(context, tab.key),
                _fillTile(
                  key: 'bulk_fill_chapters',
                  value: _chapters,
                  onChanged: (v) => setState(() => _chapters = v),
                ),
                _fillTile(
                  key: 'bulk_fill_volumes',
                  value: _volumes,
                  onChanged: (v) => setState(() => _volumes = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          MbPrimaryButton(
            key: const ValueKey('bulk_status_apply'),
            label: _l10n.translate('apply'),
            icon: Icons.check_rounded,
            onPressed: state == null
                ? null
                : () => Navigator.of(context).pop(
                    BulkSetState(
                      state,
                      fillChapters: _completed && _chapters,
                      fillVolumes: _completed && _volumes,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _stateTile(BuildContext context, String state) {
    final c = context.colors;
    final on = state == _state;
    return ListTile(
      key: ValueKey('bulk_state_$state'),
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      onTap: () => setState(() => _state = state),
      leading: Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: c.forState(state),
          shape: BoxShape.circle,
        ),
      ),
      minLeadingWidth: 10,
      title: Text(
        _l10n.translate(state),
        style: AppTypography.sans(
          color: c.text,
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
      ),
      trailing: Icon(
        on
            ? Icons.radio_button_checked_rounded
            : Icons.radio_button_unchecked_rounded,
        color: on ? c.accent : c.textMuted,
      ),
    );
  }

  /// Built for every status so the sheet keeps its height; usable only for Completed.
  Widget _fillTile({
    required String key,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final c = context.colors;
    return SwitchListTile(
      key: ValueKey(key),
      contentPadding: const EdgeInsets.only(left: 24, right: 4),
      value: _completed && value,
      onChanged: _completed ? onChanged : null,
      title: Text(
        _l10n.translate(key),
        style: AppTypography.sans(
          color: _completed ? c.text : c.textMuted,
          fontSize: 14,
        ),
      ),
    );
  }
}
