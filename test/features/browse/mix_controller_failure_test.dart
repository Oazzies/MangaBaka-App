import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/browse/controllers/mix_controller.dart';
import 'package:mangabaka_app/features/browse/models/mix_result.dart';
import 'package:mangabaka_app/features/browse/services/mix_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_services.dart';
import '../../support/fixtures.dart';

class _Mix extends Fake implements MixService {
  bool fail = false;

  @override
  Future<MixResult> fetchMix({
    required List<int> seriesIds,
    int limit = 24,
    List<String>? contentRating,
    List<String>? notContentRating,
    bool strict = false,
    String? blendUserId,
    String? excludeUserLibrary,
  }) async {
    if (fail) throw Exception('mix down');
    return MixResult(
      series: [Series.fromSimilarJson(Fixtures.seriesJson(9))],
      dna: const [],
      seedCount: 1,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => '.',
        );
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
  });

  test('a failed refresh keeps the mix already shown', () async {
    final mix = _Mix();
    getIt
      ..registerSingleton<MixService>(mix)
      ..registerSingleton<ProfileAuthService>(FakeAuth(signedIn: false));
    final controller = MixController();

    controller.addSeed(Series.fromSimilarJson(Fixtures.seriesJson(1)));
    await Future<void>.delayed(Duration.zero);
    final shown = controller.results.map((s) => s.id).toList();
    mix.fail = true;
    await controller.refresh();

    expect(shown, isNotEmpty);
    expect(controller.error, isNotNull);
    expect(controller.results.map((s) => s.id), shown);
    controller.dispose();
  });
}
