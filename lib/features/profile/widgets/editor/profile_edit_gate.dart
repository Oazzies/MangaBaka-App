import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/exceptions/server_api_exception.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/profile/widgets/login/scope_gate.dart';

const profileEditScopeGate = ScopeGate(
  scopes: [AppConstants.profileWriteScope],
  icon: Icons.edit_rounded,
  signInTitleKey: 'profile_edit_sign_in_title',
  signInBodyKey: 'profile_edit_sign_in_body',
  reconnectTitleKey: 'profile_edit_reconnect_title',
  reconnectBodyKey: 'profile_edit_reconnect_body',
  reconnectActionKey: 'profile_edit_reconnect_action',
);

const String newerProfileBlocksCode = 'newer_profile_blocks';

bool isNewerProfileBlocks(Object error) =>
    error is ServerApiException && error.code == newerProfileBlocksCode;

String profileEditErrorMessage(Object error, LocalizationService l10n) {
  if (error is ServerApiException) {
    if (error.code == newerProfileBlocksCode) {
      return l10n.translate('profile_edit_error_newer_blocks');
    }
    if (error.isMissingScope) {
      return l10n.translate(profileEditScopeGate.reconnectBodyKey);
    }
    if (error.statusCode >= 400 &&
        error.statusCode < 500 &&
        error.statusCode != 404 &&
        error.statusCode != 429) {
      final server = error.serverMessage;
      return server == null
          ? l10n.translate('profile_edit_error_rejected_plain')
          : l10n
                .translate('profile_edit_error_rejected')
                .replaceAll('{message}', server);
    }
  }
  return ErrorMessages.describe(error, l10n);
}
