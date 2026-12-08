import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/updates/services/update_signing_key.dart';

void main() {
  test('the pinned key is the placeholder or a raw 32-byte Ed25519 key', () {
    const key = UpdateSigningKey.publicKeyBase64;
    if (key == 'UNSET_UPDATE_SIGNING_PUBLIC_KEY') return;

    expect(base64.decode(key), hasLength(32));
  });
}
