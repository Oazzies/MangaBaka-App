import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/browse/models/series_languages.dart';

void main() {
  const chineseCodes = [
    'zh',
    'zh-Hans',
    'zh-Hant',
    'zh-Hans-CN',
    'zh-Hant-TW',
    'zh-Hant-HK',
    'yue-Hant-HK',
  ];

  final languages = [...SeriesLanguages.common, ...SeriesLanguages.others];

  test('every language is offered once', () {
    expect(languages.toSet(), hasLength(languages.length));
  });

  test('every language has an English name', () {
    final english =
        jsonDecode(File('assets/lang/en.json').readAsStringSync())
            as Map<String, dynamic>;
    final strings = english['strings'] as Map<String, dynamic>;
    for (final code in languages) {
      expect(strings, contains(SeriesLanguages.nameKey(code)), reason: code);
    }
  });

  test('Chinese is one choice that reaches every code the API uses', () {
    expect(languages.where(chineseCodes.contains), ['zh']);
    expect(SeriesLanguages.toApi(['zh']), chineseCodes);
  });

  test('other languages are sent as they are', () {
    expect(SeriesLanguages.toApi(['ja', 'es-la']), ['ja', 'es-la']);
  });

  test('25 codes fit in one filter, and Chinese counts for seven', () {
    final plain = languages.where((l) => l != 'zh');
    expect(SeriesLanguages.fits(plain.take(25).toList()), isTrue);
    expect(SeriesLanguages.fits(plain.take(26).toList()), isFalse);
    expect(SeriesLanguages.fits([...plain.take(18), 'zh']), isTrue);
    expect(SeriesLanguages.fits([...plain.take(19), 'zh']), isFalse);
  });

  test('each filter reaches its own parameter', () {
    final params = SearchFilters(
      originalLanguage: const ['ko'],
      originalLanguageNot: const ['ja'],
      availableLanguage: const ['en', 'zh'],
      availableLanguageNot: const ['es'],
    ).toMap();

    expect(params, {
      'original_language': ['ko'],
      'original_language_not': ['ja'],
      'available_language': ['en', ...chineseCodes],
      'available_language_not': ['es'],
    });
  });
}
