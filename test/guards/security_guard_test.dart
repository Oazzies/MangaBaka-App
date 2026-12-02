import 'package:flutter_test/flutter_test.dart';

import 'rules/security_rule.dart';
import 'support/guard.dart';

void main() {
  test('lib keeps to the security rules', () {
    expectGuard(securityRule);
  });

  group('fixture', () {
    test('catches each kind', () {
      final found = runFixture(securityRule, {
        'lib/features/x/widgets/a.dart': '''
import 'package:webview_flutter/webview_flutter.dart';
void open(Uri uri) => launchUrl(uri);
final c = HttpClient()..badCertificateCallback = (_, _, _) => true;
class O extends HttpOverrides {}
Future<void> run() => Process.run('sh', []);
final secret = dotenv.env['API_SECRET'];
final any = dotenv.env[name];
''',
      });
      expect(
        found.map((v) => '${v.line} ${v.kind}'),
        unorderedEquals([
          '1 webview',
          '2 launch-url',
          '3 bad-certificate',
          '4 http-overrides',
          '5 process',
          '6 dotenv-key',
          '7 dotenv-key',
        ]),
      );
    });

    test('allows the allowlisted files and keys, and an excuse', () {
      const ok = 'security-ok';
      final found = runFixture(securityRule, {
        externalLinksFile: 'Future<bool> open(Uri u) => launchUrl(u);',
        processFiles.first: "Future<void> r() => Process.run('xdg-mime', []);",
        'lib/features/x/services/auth.dart':
            '''
final id = dotenv.env['MANGABAKA_APP_CLIENT_ID'] ?? '';
// $ok: the store page is a fixed https URL
void store() => launchUrl(storeUri);
''',
      });
      expect(found, isEmpty);
    });
  });
}
