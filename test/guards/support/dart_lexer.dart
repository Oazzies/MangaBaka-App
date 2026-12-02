/// The same text three times, column for column: [code] without comments,
/// [bare] also without string contents, [literal] only the literal characters
/// of outermost strings (no quotes, escapes, interpolated code or its strings).
class StrippedSource {
  final String code;
  final String bare;
  final String literal;

  const StrippedSource(this.code, this.bare, this.literal);
}

sealed class _Context {}

class _CodeContext extends _Context {
  final bool interpolation;
  int braces = 0;

  _CodeContext({this.interpolation = false});
}

class _StringContext extends _Context {
  final String quote;
  final bool raw;

  _StringContext(this.quote, {required this.raw});

  bool get multiline => quote.length == 3;
}

/// Not a full Dart lexer: just enough to tell code, comments and strings apart.
StrippedSource stripDart(String source) {
  final code = StringBuffer();
  final bare = StringBuffer();
  final literal = StringBuffer();
  final stack = <_Context>[_CodeContext()];
  var strings = 0;

  void emit(
    String c, {
    bool comment = false,
    bool content = false,
    bool text = false,
  }) {
    if (c == '\n') {
      code.write(c);
      bare.write(c);
      literal.write(c);
      return;
    }
    code.write(comment ? ' ' : c);
    bare.write(comment || content ? ' ' : c);
    literal.write(text ? c : ' ');
  }

  bool at(int i, String s) => source.startsWith(s, i);

  var i = 0;
  while (i < source.length) {
    final c = source[i];
    final top = stack.last;
    if (top is _CodeContext) {
      if (at(i, '//')) {
        while (i < source.length && source[i] != '\n') {
          emit(source[i++], comment: true);
        }
        continue;
      }
      if (at(i, '/*')) {
        var depth = 0;
        do {
          if (at(i, '/*')) {
            depth++;
            emit(source[i++], comment: true);
          } else if (at(i, '*/')) {
            depth--;
            emit(source[i++], comment: true);
          }
          if (i < source.length) emit(source[i++], comment: true);
        } while (depth > 0 && i < source.length);
        continue;
      }
      final raw =
          (c == 'r' || c == 'R') &&
          i + 1 < source.length &&
          (source[i + 1] == "'" || source[i + 1] == '"') &&
          (i == 0 || !RegExp(r'[\w$]').hasMatch(source[i - 1]));
      final q = raw ? i + 1 : i;
      if (q < source.length && (source[q] == "'" || source[q] == '"')) {
        final mark = source[q];
        final quote = at(q, mark * 3) ? mark * 3 : mark;
        for (var k = i; k < q + quote.length; k++) {
          emit(source[k], content: strings > 0);
        }
        i = q + quote.length;
        stack.add(_StringContext(quote, raw: raw));
        strings++;
        continue;
      }
      if (c == '{') top.braces++;
      if (c == '}') {
        if (top.interpolation && top.braces == 0) {
          stack.removeLast();
          emit(c, content: true);
          i++;
          continue;
        }
        top.braces--;
      }
      emit(c, content: strings > 0);
      i++;
      continue;
    }

    final string = top as _StringContext;
    if (!string.raw && c == r'\' && i + 1 < source.length) {
      emit(c, content: true);
      emit(source[i + 1], content: true);
      i += 2;
      continue;
    }
    if (at(i, string.quote)) {
      stack.removeLast();
      strings--;
      for (var k = 0; k < string.quote.length; k++) {
        emit(source[i + k], content: strings > 0);
      }
      i += string.quote.length;
      continue;
    }
    if (c == '\n' && !string.multiline) {
      // An unterminated single-line string: recover rather than blank the rest of the file.
      stack.removeLast();
      strings--;
      emit(c);
      i++;
      continue;
    }
    if (!string.raw && at(i, r'${')) {
      emit(source[i], content: true);
      emit(source[i + 1], content: true);
      i += 2;
      stack.add(_CodeContext(interpolation: true));
      continue;
    }
    emit(c, content: true, text: strings == 1);
    i++;
  }
  return StrippedSource(code.toString(), bare.toString(), literal.toString());
}
