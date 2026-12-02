import 'package:flutter_test/flutter_test.dart';

import 'rules/test_mirror_rule.dart';
import 'support/guard.dart';

void main() {
  test('controllers and services have mirrored tests', () {
    expectGuard(testMirrorRule);
  });

  group('fixture', () {
    test('catches a controller and a service without a test', () {
      final found = runFixture(testMirrorRule, {
        'lib/features/x/controllers/x_controller.dart': '',
        'lib/core/network/api_client.dart': '',
        'lib/core/services/clock.dart': '',
        'test/features/y/x_controller_test.dart': '',
      });
      expect(found.map((v) => v.path), [
        'lib/core/services/clock.dart',
        'lib/features/x/controllers/x_controller.dart',
      ]);
    });

    test('finds tests at any depth, skips parts, honours an excuse', () {
      const ok = 'test-mirror-ok';
      final found = runFixture(testMirrorRule, {
        'lib/features/x/services/x_service.dart': "part 'x_part.dart';",
        'lib/features/x/services/x_part.dart': "part of 'x_service.dart';",
        'test/features/x/deep/x_service_test.dart': '',
        'lib/features/x/services/x_errors.dart':
            '// $ok: only exception types, tested through x_service',
      });
      expect(found, isEmpty);
    });
  });
}
