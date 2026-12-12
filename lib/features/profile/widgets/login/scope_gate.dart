import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';

enum ScopeAccess {
  ready,

  signedOut,

  /// Signed in from before the feature existed: the grant lacks its scopes.
  needsReconnect,
}

/// A feature behind OAuth scopes that older sessions lack: they sign in again, never refresh into it.
class ScopeGate {
  final List<String> scopes;
  final IconData icon;
  final String signInTitleKey;
  final String signInBodyKey;
  final String reconnectTitleKey;
  final String reconnectBodyKey;
  final String reconnectActionKey;

  const ScopeGate({
    required this.scopes,
    required this.icon,
    required this.signInTitleKey,
    required this.signInBodyKey,
    required this.reconnectTitleKey,
    required this.reconnectBodyKey,
    required this.reconnectActionKey,
  });

  ScopeAccess accessOf(ProfileAuthService auth) {
    if (!auth.isLoggedIn) return ScopeAccess.signedOut;
    return auth.hasScopes(scopes)
        ? ScopeAccess.ready
        : ScopeAccess.needsReconnect;
  }

  String titleKey(ScopeAccess access) =>
      access == ScopeAccess.needsReconnect ? reconnectTitleKey : signInTitleKey;

  String bodyKey(ScopeAccess access) =>
      access == ScopeAccess.needsReconnect ? reconnectBodyKey : signInBodyKey;

  String actionKey(ScopeAccess access) =>
      access == ScopeAccess.needsReconnect ? reconnectActionKey : 'sign_in';
}

Future<bool> signInForScope(
  BuildContext context,
  ProfileAuthService auth,
  ScopeGate gate,
) async {
  try {
    await auth.login();
  } on AuthCancelledException {
    return false;
  } catch (e) {
    LoggingService.logger.warning('Sign-in for ${gate.scopes} failed: $e');
    if (context.mounted) {
      AppSnackBar.show(
        context,
        LocalizationService().translate('login_failed_retry'),
        isError: true,
      );
    }
    return false;
  }
  return gate.accessOf(auth) == ScopeAccess.ready;
}

/// Asks first; true once the session holds the gate's scopes.
Future<bool> ensureScopeAccess(
  BuildContext context,
  ProfileAuthService auth,
  ScopeGate gate,
) async {
  final access = gate.accessOf(auth);
  if (access == ScopeAccess.ready) return true;
  final l10n = LocalizationService();
  final go = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: context.colors.surface,
      title: Text(
        l10n.translate(gate.titleKey(access)),
        style: AppTypography.sans(
          color: context.colors.text,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: Text(
        l10n.translate(gate.bodyKey(access)),
        style: AppTypography.sans(
          color: context.colors.textMuted,
          fontSize: 14,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.translate('cancel')),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.translate(gate.actionKey(access))),
        ),
      ],
    ),
  );
  if (go != true || !context.mounted) return false;
  return signInForScope(context, auth, gate);
}

class ScopeAccessPrompt extends StatelessWidget {
  final ScopeGate gate;
  final ScopeAccess access;
  final ProfileAuthService auth;
  final VoidCallback? onReady;
  final String? signedOutMessage;

  const ScopeAccessPrompt({
    super.key,
    required this.gate,
    required this.access,
    required this.auth,
    this.onReady,
    this.signedOutMessage,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final c = context.colors;
    final reconnect = access == ScopeAccess.needsReconnect;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                reconnect ? Icons.key_rounded : gate.icon,
                color: c.accent,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.translate(gate.titleKey(access)),
                  style: AppTypography.sans(
                    color: c.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            reconnect
                ? l10n.translate(gate.reconnectBodyKey)
                : (signedOutMessage ?? l10n.translate(gate.signInBodyKey)),
            style: AppTypography.sans(
              color: c.textMuted,
              fontSize: 13.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          MbPrimaryButton(
            label: l10n.translate(gate.actionKey(access)),
            icon: Icons.login_rounded,
            onPressed: () async {
              if (await signInForScope(context, auth, gate)) onReady?.call();
            },
          ),
        ],
      ),
    );
  }
}
