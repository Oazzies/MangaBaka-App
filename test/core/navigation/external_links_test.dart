import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/navigation/external_links.dart';

void main() {
  group('ExternalLinks.parse', () {
    test('accepts http and https URLs with a host', () {
      expect(ExternalLinks.parse('https://mangabaka.org/series/1'), isNotNull);
      expect(ExternalLinks.parse('HTTP://example.com'), isNotNull);
    });

    test('refuses other schemes, relative and empty input', () {
      for (final raw in [
        null,
        '',
        'javascript:alert(1)',
        'intent://scan#Intent;end',
        'file:///etc/passwd',
        'mailto:someone@example.com',
        '/relative/path',
        'https://',
      ]) {
        expect(ExternalLinks.parse(raw), isNull, reason: raw);
      }
    });
  });

  test('open refuses a disallowed scheme without launching', () async {
    expect(await ExternalLinks.open(Uri.parse('file:///tmp/x')), isFalse);
    expect(await ExternalLinks.openString('ftp://example.com'), isFalse);
  });
}
