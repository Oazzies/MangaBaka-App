part of 'search_utils.dart';

class PreparedQuery {
  final String rawLower;
  final bool keepApostrophes;
  final String normalized;
  final List<String> words;
  final String compact;

  PreparedQuery._(String query)
    : this._fromNormalized(
        rawLower: query.trim().toLowerCase(),
        keepApostrophes: SearchUtils.containsApostrophe(query),
        normalized: SearchUtils.normalize(
          query,
          keepApostrophes: SearchUtils.containsApostrophe(query),
        ),
      );

  PreparedQuery._fromNormalized({
    required this.rawLower,
    required this.keepApostrophes,
    required this.normalized,
  }) : words = _splitWords(normalized),
       compact = normalized.replaceAll(' ', '');

  static List<String> _splitWords(String normalized) =>
      normalized.isEmpty ? const [] : normalized.split(' ');

  bool get isEmpty => rawLower.isEmpty;

  bool matches(String candidate) => matchesText(SearchText(candidate));

  bool matchesText(SearchText candidate) {
    if (isEmpty) return true;
    if (candidate.raw.isEmpty) return false;
    if (normalized.isEmpty) {
      return candidate.raw.toLowerCase().contains(rawLower);
    }
    final cleaned = candidate._cleaned(keepApostrophes);
    return cleaned.joined.contains(compact) ||
        words.length > 1 && words.every(cleaned.text.contains);
  }

  bool startsWith(String candidate) => startsWithText(SearchText(candidate));

  bool startsWithText(SearchText candidate) {
    if (isEmpty) return true;
    if (candidate.raw.isEmpty) return false;
    if (normalized.isEmpty) {
      return candidate.raw.toLowerCase().startsWith(rawLower);
    }
    return candidate._cleaned(keepApostrophes).joined.startsWith(compact);
  }

  bool exactMatch(String candidate) {
    if (isEmpty) return candidate.trim().isEmpty;
    if (candidate.isEmpty) return false;
    if (normalized.isEmpty) {
      return candidate.trim().toLowerCase() == rawLower;
    }
    final norm = SearchUtils.normalize(
      candidate,
      keepApostrophes: keepApostrophes,
    );
    if (norm.isEmpty) return false;
    return norm == normalized || norm.replaceAll(' ', '') == compact;
  }
}

/// A text to search in. Keep it when the same text is searched again, so it is cleaned only once.
class SearchText {
  SearchText(this.raw);

  final String raw;

  late final _CleanText _plain = _CleanText(SearchUtils.normalize(raw));
  late final _CleanText _quoted = SearchUtils.containsApostrophe(raw)
      ? _CleanText(SearchUtils.normalize(raw, keepApostrophes: true))
      : _plain;

  _CleanText _cleaned(bool keepApostrophes) =>
      keepApostrophes ? _quoted : _plain;
}

class _CleanText {
  _CleanText(this.text);

  final String text;
  late final String joined = text.replaceAll(' ', '');
}
