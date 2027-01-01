import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/features/library/models/waiting_edit.dart';
import 'package:mangabaka_app/features/library/services/edits/waiting_edits.dart';

class LogoutDialog extends StatefulWidget {
  final WaitingEdits? waitingEdits;

  const LogoutDialog({super.key, this.waitingEdits});

  /// Changes that still wait are sent first; what then remains is named as lost.
  static Future<bool?> showLogoutConfirmationDialog(
    BuildContext context, {
    WaitingEdits? waitingEdits,
  }) => showDialog<bool>(
    context: context,
    builder: (_) => LogoutDialog(waitingEdits: waitingEdits),
  );

  @override
  State<LogoutDialog> createState() => _LogoutDialogState();
}

class _LogoutDialogState extends State<LogoutDialog> {
  static const Duration _sendLimit = Duration(seconds: 10);

  final LocalizationService _l10n = LocalizationService();
  late final bool _hadWaiting =
      widget.waitingEdits?.list.value.isNotEmpty ?? false;
  late bool _isSending = _hadWaiting;

  @override
  void initState() {
    super.initState();
    if (_hadWaiting) _sendWaiting();
  }

  Future<void> _sendWaiting() async {
    await widget.waitingEdits!.sendNow().timeout(_sendLimit, onTimeout: () {});
    if (mounted) setState(() => _isSending = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AlertDialog(
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppConstants.largeRadius),
      ),
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
      contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      scrollable: true,
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: c.error.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.logout_rounded, color: c.error, size: 24),
          ),
          const SizedBox(width: 12),
          Text(
            _l10n.translate('logout').toUpperCase(),
            style: AppTypography.display(color: c.text, fontSize: 20),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _l10n.translate('logout_confirmation'),
            style: AppTypography.sans(color: c.text, fontSize: 16),
          ),
          const SizedBox(height: 16),
          _Notice(
            mark: _Mark(icon: Icons.priority_high_rounded, color: c.warning),
            text: _l10n.translate('logout_warning'),
          ),
          if (_hadWaiting) ...[const SizedBox(height: 8), _waiting(context)],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          child: Text(
            _l10n.translate('cancel'),
            style: AppTypography.sans(
              color: c.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 4),
        FilledButton(
          onPressed: _isSending ? null : () => Navigator.pop(context, true),
          style: FilledButton.styleFrom(
            backgroundColor: c.error,
            foregroundColor: c.on(c.error),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppConstants.pillRadius),
            ),
          ),
          child: Text(
            _l10n.translate('logout'),
            style: AppTypography.sans(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  Widget _waiting(BuildContext context) {
    final c = context.colors;
    return ValueListenableBuilder<List<WaitingEdit>>(
      valueListenable: widget.waitingEdits!.list,
      builder: (context, waiting, _) {
        final count = waiting.changes;
        if (count == 0) {
          return _Notice(
            mark: _Mark(icon: Icons.check_rounded, color: c.success),
            text: _l10n.translate('logout_sent'),
          );
        }
        if (_isSending) {
          return _Notice(
            mark: const MbSpinner(size: 20, strokeWidth: 2),
            text: _l10n.translate('logout_sending'),
          );
        }
        return _Notice(
          mark: _Mark(icon: Icons.priority_high_rounded, color: c.error),
          text: _l10n
              .translate(count == 1 ? 'logout_unsent_one' : 'logout_unsent')
              .replaceAll('{count}', '$count'),
        );
      },
    );
  }
}

class _Notice extends StatelessWidget {
  final Widget mark;
  final String text;

  const _Notice({required this.mark, required this.text});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      // Two lines of text, so the window keeps its height when the text changes.
      constraints: const BoxConstraints(minHeight: 62),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.surfaceRaised,
        borderRadius: BorderRadius.circular(AppConstants.denseRadius),
      ),
      child: Row(
        children: [
          SizedBox(width: 28, height: 28, child: Center(child: mark)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: AppTypography.sans(
                color: c.text,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Mark extends StatelessWidget {
  final IconData icon;
  final Color color;

  const _Mark({required this.icon, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    width: 28,
    height: 28,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Icon(icon, color: context.colors.on(color), size: 18),
  );
}
