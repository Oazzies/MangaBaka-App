import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android asks for no access to media or shared storage', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    for (final name in [
      'READ_EXTERNAL_STORAGE',
      'READ_MEDIA_IMAGES',
      'READ_MEDIA_VIDEO',
      'READ_MEDIA_AUDIO',
    ]) {
      expect(
        manifest,
        matches(
          RegExp(
            '<uses-permission\\s+android:name="android\\.permission\\.$name"'
            '\\s+tools:node="remove"\\s*/>',
          ),
        ),
        reason: name,
      );
    }
  });
}
