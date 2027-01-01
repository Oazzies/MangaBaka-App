import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mangabaka_app/core/theme/fixed_colors.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';

class BrowserSignInPrompt extends StatelessWidget {
  final ProfileAuthService auth;
  final Widget child;

  const BrowserSignInPrompt({
    super.key,
    required this.auth,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        ValueListenableBuilder<bool>(
          valueListenable: auth.awaitingBrowser,
          builder: (context, waiting, _) {
            if (!waiting) return const SizedBox.shrink();
            return _Card(auth: auth);
          },
        ),
      ],
    );
  }
}

class _Card extends StatefulWidget {
  final ProfileAuthService auth;

  const _Card({required this.auth});

  @override
  State<_Card> createState() => _CardState();
}

class _CardState extends State<_Card> {
  static final _pressKeys = {
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.space,
  };

  /// The page behind the card keeps the focus, and a press there would start a second sign-in.
  /// Taking the focus instead loses it when the card closes while the browser is in front.
  static KeyEventResult _holdPresses(KeyEvent event) =>
      _pressKeys.contains(event.logicalKey)
      ? KeyEventResult.handled
      : KeyEventResult.ignored;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addEarlyKeyEventHandler(_holdPresses);
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_holdPresses);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    return Positioned.fill(
      child: Material(
        color: FixedColors.dim.withValues(
          alpha: context.colors.isDark ? 0.72 : 0.45,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Container(
              margin: const EdgeInsets.all(24),
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: context.colors.surface,
                borderRadius: BorderRadius.circular(AppConstants.largeRadius),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MbSpinner(
                    size: 22,
                    strokeWidth: 2.5,
                    color: context.colors.accent,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    l10n.translate('auth_waiting_title').toUpperCase(),
                    style: AppTypography.display(
                      color: context.colors.text,
                      fontSize: 20,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l10n.translate('auth_waiting_body'),
                    style: AppTypography.sans(
                      color: context.colors.textMuted,
                      fontSize: 14.5,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: widget.auth.cancelLogin,
                        style: TextButton.styleFrom(
                          foregroundColor: context.colors.textMuted,
                        ),
                        child: Text(l10n.translate('cancel')),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: widget.auth.reopenBrowser,
                        child: Text(l10n.translate('auth_reopen_browser')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
