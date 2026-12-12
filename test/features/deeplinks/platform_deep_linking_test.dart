import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android leaves links to app_links, not the Flutter router', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(
      RegExp(
        r'android:name="flutter_deeplinking_enabled"\s+android:value="false"',
      ).hasMatch(manifest),
      isTrue,
    );
  });

  test('iOS leaves links to app_links, not the Flutter router', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(
      RegExp(
        r'<key>FlutterDeepLinkingEnabled</key>\s*<false/>',
      ).hasMatch(plist),
      isTrue,
    );
  });
}
