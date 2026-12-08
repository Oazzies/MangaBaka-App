import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/series/services/metadata_cache.dart';
import 'package:mangabaka_app/features/series/services/metadata_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
  });

  test('an unchanged list is not written again', () async {
    final cache = MetadataCache();

    expect(await cache.writeIfChanged(MetadataCache.tagsKey, '[1]'), isTrue);
    expect(await cache.writeIfChanged(MetadataCache.tagsKey, '[1]'), isFalse);
    expect(await cache.writeIfChanged(MetadataCache.tagsKey, '[2]'), isTrue);
    expect(await cache.read(MetadataCache.tagsKey), isEmpty);
  });

  test('an unknown tag id gets a localized fallback name', () async {
    LocalizationService.resetForTesting();
    await LocalizationService().init();

    expect(MetadataService().getTagName(7), 'Tag 7');
  });
}
