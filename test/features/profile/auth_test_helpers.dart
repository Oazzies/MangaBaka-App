import 'dart:async';
import 'dart:io';

import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:mangabaka_app/features/profile/models/mb_profile.dart';
import 'package:mangabaka_app/features/profile/services/auth/auth_network_client.dart';
import 'package:mangabaka_app/features/profile/services/auth/auth_storage.dart';

class MemoryAuthStorage extends AuthStorage {
  MemoryAuthStorage() : super(allowInsecureFallback: false);

  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String? value) async {
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<void> deleteAll() async => values.clear();
}

/// Holds reads of one key until released, to open the gaps a real platform channel has.
class GatedStorage extends MemoryAuthStorage {
  final Map<String, Completer<void>> _gates = {};
  final Map<String, Completer<void>> _reached = {};
  final Set<String> failWrites = {};
  final Map<String, Completer<void>> writeGates = {};

  Future<void> hold(String key) {
    _gates[key] = Completer<void>();
    return (_reached[key] = Completer<void>()).future;
  }

  void release(String key) => _gates.remove(key)?.complete();

  @override
  Future<String?> read(String key) async {
    final gate = _gates[key];
    if (gate != null) {
      final reached = _reached[key];
      if (reached != null && !reached.isCompleted) reached.complete();
      await gate.future;
    }
    return super.read(key);
  }

  @override
  Future<void> write(String key, String? value) async {
    if (failWrites.contains(key)) throw const FileSystemException('locked');
    await writeGates[key]?.future;
    return super.write(key, value);
  }
}

class FakeAuthNetwork extends AuthNetworkClient {
  final List<String> revoked = [];

  @override
  Future<MbProfile> fetchProfile(AuthorizedSend send) async =>
      MbProfile(id: 'user-1', role: 'user', scopes: const []);

  @override
  Future<void> revokeRefreshToken(
    String refreshToken, {
    required String clientId,
  }) async => revoked.add(refreshToken);
}

TokenResponse tokens(
  String access, {
  String? refresh,
  Duration expiresIn = const Duration(hours: 1),
}) =>
    TokenResponse(
      access,
      refresh,
      DateTime.now().add(expiresIn),
      null,
      'Bearer',
      null,
      null,
    );

void seedSession(
  MemoryAuthStorage storage, {
  String access = 'old',
  String? refresh = 'refresh-1',
  Duration expiresIn = const Duration(hours: 1),
}) {
  storage.values[AuthStorage.kAccessToken] = access;
  if (refresh != null) storage.values[AuthStorage.kRefreshToken] = refresh;
  storage.values[AuthStorage.kAccessTokenExp] =
      DateTime.now().toUtc().add(expiresIn).toIso8601String();
}
