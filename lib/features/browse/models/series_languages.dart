import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/utils/search_utils.dart';

/// The languages the API knows at least one series in, as API codes except for [chinese].
abstract final class SeriesLanguages {
  /// One choice for every code in [_chineseCodes].
  static const chinese = 'zh';

  /// Most series first.
  static const common = [
    'ja',
    'en',
    'ko',
    chinese,
    'es',
    'fr',
    'es-la',
    'de',
    'id',
    'it',
  ];

  static const others = [
    'ar',
    'bg',
    'bn',
    'bs',
    'ca',
    'cs',
    'da',
    'el',
    'et',
    'eu',
    'fi',
    'gl',
    'he',
    'hr',
    'hu',
    'ms',
    'nl',
    'no',
    'pl',
    'pt',
    'pt-br',
    'ro',
    'ru',
    'sr',
    'sv',
    'th',
    'tl',
    'tr',
    'uk',
    'vi',
  ];

  /// The API matches codes exactly: `zh` alone misses most Chinese series.
  static const _chineseCodes = [
    'zh',
    'zh-Hans',
    'zh-Hant',
    'zh-Hans-CN',
    'zh-Hant-TW',
    'zh-Hant-HK',
    'yue-Hant-HK',
  ];

  /// More than this many values in one parameter answers 400.
  static const _maxCodes = 25;

  static List<String> toApi(List<String> picked) => [
    for (final code in picked)
      if (code == chinese) ..._chineseCodes else code,
  ];

  static bool fits(List<String> picked) => toApi(picked).length <= _maxCodes;

  static String nameKey(String code) => 'language_${code.replaceAll('-', '_')}';

  /// [common] in its own order, then [others] by name.
  static List<Map<String, dynamic>> options(LocalizationService l10n) {
    Map<String, dynamic> option(String code) => {
      'value': code,
      'label': l10n.translate(nameKey(code)),
    };
    final rest = others.map(option).toList()
      ..sort((a, b) => _sortName(a).compareTo(_sortName(b)));
    return [...common.map(option), ...rest];
  }

  static String _sortName(Map<String, dynamic> option) =>
      SearchUtils.normalize(option['label'] as String);
}
