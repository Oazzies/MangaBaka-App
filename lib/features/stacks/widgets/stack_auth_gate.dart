import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/profile/widgets/login/scope_gate.dart';

const stacksScopeGate = ScopeGate(
  scopes: AppConstants.stackOauthScopes,
  icon: Icons.layers_rounded,
  signInTitleKey: 'stacks_sign_in_title',
  signInBodyKey: 'stacks_sign_in_body',
  reconnectTitleKey: 'stacks_reconnect_title',
  reconnectBodyKey: 'stacks_reconnect_body',
  reconnectActionKey: 'stacks_reconnect_action',
);

ScopeAccess stackAccess(ProfileAuthService auth) =>
    stacksScopeGate.accessOf(auth);

Future<bool> ensureStackAccess(
  BuildContext context,
  ProfileAuthService auth,
) => ensureScopeAccess(context, auth, stacksScopeGate);
