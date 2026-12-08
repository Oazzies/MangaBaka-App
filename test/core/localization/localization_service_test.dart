import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    LocalizationService.resetForTesting();
    SharedPreferences.setMockInitialValues({});
    
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMessageHandler(
      'flutter/assets',
      (ByteData? message) async {
        final String key = utf8.decode(message!.buffer.asUint8List());
        if (key == 'assets/languages.json') {
          return ByteData.view(utf8.encode(json.encode({
            'en': {
              'name': 'English',
              'native_name': 'English',
              'translators': ['Admin']
            },
            'ja': {
              'name': 'Japanese',
              'native_name': '日本語',
              'translators': ['Baka']
            }
          })).buffer);
        } else if (key == 'assets/lang/en.json') {
          return ByteData.view(utf8.encode(json.encode({
            'strings': {
              'app_title': 'MangaBaka',
              'open_link': 'Open {name}',
              'only_in_english': 'Only in English'
            }
          })).buffer);
        } else if (key == 'assets/lang/ja.json') {
          return ByteData.view(utf8.encode(json.encode({
            'strings': {
              'app_title': 'まんがバカ',
              'open_link': '{name}を開く'
            }
          })).buffer);
        }
        return null;
      },
    );
  });

  group('LocalizationService', () {
    test('initializes with default language (en)', () async {
      final service = LocalizationService();
      await service.init();

      expect(service.currentLanguage, 'en');
      expect(service.translate('app_title'), 'MangaBaka');
      expect(service.translate('non_existent'), 'non_existent');
    });

    test('loads saved language from SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({
        'mangabaka_app_language_pref': 'ja',
      });

      final service = LocalizationService();
      await service.init();

      expect(service.currentLanguage, 'ja');
      expect(service.translate('app_title'), 'まんがバカ');
    });

    test('setLanguage updates language and persists', () async {
      final service = LocalizationService();
      await service.init();

      await service.setLanguage('ja');
      expect(service.currentLanguage, 'ja');
      expect(service.translate('app_title'), 'まんがバカ');

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('mangabaka_app_language_pref'), 'ja');
    });

    test('a slower earlier language load does not override a newer pick',
        () async {
      final service = LocalizationService();
      await service.init();
      rootBundle.clear();
      addTearDown(rootBundle.clear);
      final jaGate = Completer<void>();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMessageHandler('flutter/assets', (message) async {
        final key = utf8.decode(message!.buffer.asUint8List());
        final strings = switch (key) {
          'assets/lang/ja.json' => {'app_title': 'まんがバカ'},
          'assets/lang/en.json' => {'app_title': 'MangaBaka'},
          _ => null,
        };
        if (strings == null) return null;
        if (key.endsWith('ja.json')) await jaGate.future;
        return ByteData.view(
          utf8.encode(json.encode({'strings': strings})).buffer,
        );
      });

      final slow = service.setLanguage('ja');
      await service.setLanguage('en');
      jaGate.complete();
      await slow;

      expect(service.currentLanguage, 'en');
      expect(service.translate('app_title'), 'MangaBaka');
    });

    test('defaults to English when translation is missing in target language', () async {
      SharedPreferences.setMockInitialValues({
        'mangabaka_app_language_pref': 'ja',
      });

      final service = LocalizationService();
      await service.init();

      expect(service.translate('only_in_english'), 'Only in English');
    });

    test('getLanguages returns correct list', () async {
      final service = LocalizationService();
      await service.init();

      final languages = service.getLanguages();
      expect(languages.length, 2);
      expect(languages[0]['code'], 'en');
      expect(languages[1]['code'], 'ja');
      expect(languages[1]['name'], 'Japanese');
    });

    test('bundled languages manifest and locale files exist', () {
      final manifestFile = File('assets/languages.json');
      expect(manifestFile.existsSync(), isTrue);

      final manifest =
          json.decode(manifestFile.readAsStringSync()) as Map<String, dynamic>;
      expect(manifest, contains('en'));

      for (final code in manifest.keys) {
        final localeFile = File('assets/lang/$code.json');
        expect(
          localeFile.existsSync(),
          isTrue,
          reason: 'Missing locale file for $code',
        );
        final data =
            json.decode(localeFile.readAsStringSync()) as Map<String, dynamic>;
        expect(data['strings'], isA<Map<String, dynamic>>());
      }
    });
  });
}
