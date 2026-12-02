import 'package:flutter_test/flutter_test.dart';

import 'rules/feature_folders_rule.dart';
import 'support/guard.dart';

void main() {
  test('features keep to their folders', () {
    expectGuard(featureFoldersRule);
  });

  group('fixture', () {
    test('catches a stray folder, weighted by its files, and a root file', () {
      final found = runFixture(featureFoldersRule, {
        'lib/features/x/helpers/a.dart': '',
        'lib/features/x/helpers/deep/b.dart': '',
        'lib/features/x/x_service.dart': '',
        'lib/features/x/services/sub/ok.dart': '',
      });
      expect(
        found.map((v) => '${v.path} ${v.kind} ${v.measure}'),
        unorderedEquals([
          'lib/features/x/helpers folder 2',
          'lib/features/x/x_service.dart root-file 1',
        ]),
      );
    });

    test('honours an excuse on a root file', () {
      const ok = 'feature-folders-ok';
      final found = runFixture(featureFoldersRule, {
        'lib/features/x/x.dart': '// $ok: the feature is a single file',
        'lib/features/x/widgets/w.dart': '',
      });
      expect(found, isEmpty);
    });
  });
}
