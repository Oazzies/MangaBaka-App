import 'package:flutter_test/flutter_test.dart';

import 'rules/smoke_coverage_rule.dart';
import 'support/guard.dart';

void main() {
  test('every screen is in the smoke route table', () {
    expectGuard(smokeCoverageRule);
  });

  group('fixture', () {
    test('catches a screen the table does not name', () {
      final found = runFixture(smokeCoverageRule, {
        smokeRouteTable: '''
// NewsScreen is mentioned only in a comment.
final routes = [SmokeRoute('home', HomeScreen, build: () => HomeScreen())];
''',
        'lib/features/home/screens/home_screen.dart':
            'class HomeScreen extends StatefulWidget {}',
        'lib/features/news/screens/news_screen.dart':
            'class NewsScreen extends StatefulWidget {}\n'
            'class _NewsScreenState {}',
      });
      expect(found.map((v) => v.detail), [
        'NewsScreen is neither routed nor listed as unreachable',
      ]);
    });

    test('accepts the unreachable list and an excuse', () {
      const ok = 'smoke-coverage-ok';
      final found = runFixture(smokeCoverageRule, {
        smokeRouteTable:
            "const unreachable = {'CameraScreen': 'needs a camera'};",
        'lib/features/x/screens/camera_screen.dart':
            'class CameraScreen extends StatefulWidget {}',
        'lib/features/x/screens/debug_screen.dart':
            '// $ok: debug builds only\n'
            'class DebugScreen extends StatelessWidget {}',
      });
      expect(found, isEmpty);
    });
  });
}
