import 'package:flutter_test/flutter_test.dart';

import 'rules/di_rule.dart';
import 'support/guard.dart';

void main() {
  test('services are resolved only at the boundaries', () {
    expectGuard(diRule);
  });

  group('fixture', () {
    test('catches getIt below the boundary and a new singleton', () {
      final found = runFixture(diRule, {
        'lib/features/x/widgets/w.dart': '''
final s = getIt<SeriesService>();
final t = GetIt.instance.get<Foo>();
''',
        'lib/core/cache.dart': '''
class Cache {
  static final Cache _instance = Cache._();
  factory Cache() => _instance;
  Cache._();
}
''',
      });
      expect(
        found.map((v) => '${v.path}:${v.line} ${v.kind}'),
        unorderedEquals([
          'lib/features/x/widgets/w.dart:1 get-it',
          'lib/features/x/widgets/w.dart:2 get-it',
          'lib/core/cache.dart:3 singleton',
        ]),
      );
    });

    test('allows boundaries, ambient singletons and an excuse', () {
      const ok = 'di-ok';
      final found = runFixture(diRule, {
        'lib/features/x/screens/s.dart': 'final s = getIt<SeriesService>();',
        'lib/desktop/screens/home/h.dart': 'final s = getIt<SeriesService>();',
        'lib/core/settings/settings_manager.dart':
            'factory SettingsManager() => _instance;',
        'lib/features/x/controllers/c.dart':
            '// $ok: a plugin callback has no constructor to inject through\n'
            'final s = getIt<SeriesService>();',
      });
      expect(found, isEmpty);
    });
  });
}
