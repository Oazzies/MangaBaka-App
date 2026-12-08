import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/profile/models/profile_edit_rules.dart';

void main() {
  group('linkProblem', () {
    test('takes http and https links with a host', () {
      expect(
        ProfileEditRules.linkProblem('https://mangabaka.org/u/me'),
        isNull,
      );
      expect(ProfileEditRules.linkProblem(' http://example.com '), isNull);
    });

    test('refuses other schemes, bare text and hostless urls', () {
      for (final link in [
        'ftp://example.com',
        'javascript:alert(1)',
        'mailto:me@example.com',
        'example.com',
        'https://',
      ]) {
        expect(
          ProfileEditRules.linkProblem(link),
          LinkProblem.notHttp,
          reason: link,
        );
      }
    });

    test('refuses a link over 500 characters', () {
      final base = 'https://example.com/';
      expect(
        ProfileEditRules.linkProblem(base + 'a' * (500 - base.length)),
        isNull,
      );
      expect(
        ProfileEditRules.linkProblem(base + 'a' * (501 - base.length)),
        LinkProblem.tooLong,
      );
    });
  });

  group('linksProblem', () {
    test('blank rows are ignored', () {
      expect(
        ProfileEditRules.linksProblem(['', 'https://a.example', ' ']),
        isNull,
      );
    });

    test('names the first bad row', () {
      expect(ProfileEditRules.linksProblem(['https://a.example', 'nope']), (
        1,
        LinkProblem.notHttp,
      ));
    });

    test('more than five links are refused', () {
      final six = [for (var i = 0; i < 6; i++) 'https://$i.example'];
      expect(ProfileEditRules.linksProblem(six)?.$2, LinkProblem.tooMany);
      expect(ProfileEditRules.linksProblem(six.take(5).toList()), isNull);
    });
  });

  test('cleanLinks trims and drops blanks', () {
    expect(ProfileEditRules.cleanLinks([' https://a.example ', '', '  ']), [
      'https://a.example',
    ]);
  });
}
