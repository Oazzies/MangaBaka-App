import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/utils/link_chip.dart';

void main() {
  test('builds a chip for an http or https link', () {
    final chip = HoverableLinkChip.fromDynamic('https://www.example.com/en/x');

    expect(chip, isA<HoverableLinkChip>());
    final link = chip! as HoverableLinkChip;
    expect(link.uri.host, 'www.example.com');
    expect(link.displayName, 'Example');
    expect(link.language, 'EN');
  });

  test('builds a chip for a link with no path', () {
    final chip = HoverableLinkChip.fromDynamic('https://example.com');

    expect(chip, isA<HoverableLinkChip>());
    final link = chip! as HoverableLinkChip;
    expect(link.uri.host, 'example.com');
    expect(link.displayName, 'Example');
    expect(link.language, isNull);
  });

  test('refuses links the browser door would not open', () {
    expect(HoverableLinkChip.fromDynamic('ftp://example.com/file'), isNull);
    expect(HoverableLinkChip.fromDynamic('file:///etc/passwd'), isNull);
    expect(HoverableLinkChip.fromDynamic('not a link'), isNull);
  });
}
