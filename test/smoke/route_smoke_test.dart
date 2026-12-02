@Tags(['smoke'])
library;

import 'package:flutter_test/flutter_test.dart';

import '../support/test_app.dart';
import 'support/error_capture.dart';
import 'support/form_factors.dart';
import 'support/smoke_known_failures.dart';
import 'support/smoke_routes.dart';
import 'support/smoke_runner.dart';

void main() {
  setUpAll(loadAppFonts);
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  for (final factor in formFactors) {
    group(factor.name, () {
      for (final route in smokeRoutes) {
        if (!route.layouts.contains(factor.layout)) continue;
        testWidgets(route.name, (tester) async {
          final errors = await runSmoke(tester, route, factor);
          final key = '${route.name} @ ${factor.name}';
          if (smokeKnownFailures.containsKey(key)) {
            expect(
              errors,
              isNotEmpty,
              reason: '"$key" passes now: remove it from smokeKnownFailures.',
            );
            return;
          }
          expect(
            describeErrors(errors),
            isEmpty,
            reason: '$key fails; fix it or list it in smokeKnownFailures.',
          );
        });
      }
    });
  }

  test('every known failure names a route and a form factor', () {
    final pairs = {
      for (final f in formFactors)
        for (final r in smokeRoutes)
          if (r.layouts.contains(f.layout)) '${r.name} @ ${f.name}',
    };
    for (final MapEntry(:key, value: why) in smokeKnownFailures.entries) {
      expect(pairs, contains(key));
      expect(why.trim(), isNotEmpty, reason: key);
    }
    for (final why in smokeUnreachable.values) {
      expect(why.trim(), isNotEmpty);
    }
  });
}
