import '../support/guard.dart';

/// The one door to the browser: it refuses anything but http and https.
const externalLinksFile = 'lib/core/navigation/external_links.dart';

/// Each spawns a process for a reason its file explains.
const processFiles = {
  'lib/features/deeplinks/deep_link_registrar.dart',
  'lib/features/updates/services/update_installer.dart',
};

const httpOverridesFiles = <String>{};

/// `.env` ships inside the binary, so only public values may be read from it.
const dotenvKeys = {'MANGABAKA_APP_CLIENT_ID', 'MANGABAKA_APP_REDIRECT_URI'};

final securityRule = GuardRule(
  id: 'security',
  doc: 'ARCHITECTURE.md#security',
  summary:
      'External URLs open only through ExternalLinks.open; no certificate '
      'bypass, HttpOverrides, process spawning or WebView outside their '
      'allowlisted files; .env is read only for its allowlisted public keys.',
  check: _check,
);

final _launch = RegExp(r'\blaunchUrl(String)?\(');
final _badCertificate = RegExp(r'\bbadCertificateCallback\b');
final _httpOverrides = RegExp(r'\bHttpOverrides\b');
final _process = RegExp(r'\bProcess\.(run|runSync|start)\(');
final _dotenvUse = RegExp(
  r'\bdotenv\.(env|get|maybeGet|getInt|getDouble|getBool)\b',
);
final _dotenvLiteral = RegExp(
  r'''\bdotenv\.(?:env\[\s*|(?:get|maybeGet|getInt|getDouble|getBool)\(\s*)'([A-Z0-9_]+)'(?:\s*\]|[\s,)])''',
);
final _webview = RegExp(
  r'''^\s*import\s+['"]package:(webview_flutter|flutter_inappwebview|webview_windows|desktop_webview_window)\b''',
);

List<Violation> _check(SourceTree tree) {
  final files = tree.dart('lib');
  final id = securityRule.id;
  return [
    ...scanLines(
      files.where((f) => f.path != externalLinksFile),
      rule: id,
      patterns: {'launch-url': _launch},
    ),
    ...scanLines(
      files,
      rule: id,
      patterns: {'bad-certificate': _badCertificate},
    ),
    ...scanLines(
      files.where((f) => !httpOverridesFiles.contains(f.path)),
      rule: id,
      patterns: {'http-overrides': _httpOverrides},
    ),
    ...scanLines(
      files.where((f) => !processFiles.contains(f.path)),
      rule: id,
      patterns: {'process': _process},
    ),
    ...scanLines(files, rule: id, patterns: {'webview': _webview}, bare: false),
    ..._dotenv(files),
  ];
}

/// Reads the literal key from the code view, where string contents survive.
List<Violation> _dotenv(List<SourceFile> files) {
  final out = <Violation>[];
  for (final file in files) {
    for (var i = 0; i < file.bare.length; i++) {
      final uses = _dotenvUse.allMatches(file.bare[i]).length;
      if (uses == 0 || file.excused(securityRule.id, i)) continue;
      final keys = [
        for (final m in _dotenvLiteral.allMatches(file.code[i])) m.group(1)!,
      ];
      final unknown = keys.where((k) => !dotenvKeys.contains(k)).toList();
      if (keys.length == uses && unknown.isEmpty) continue;
      out.add(
        Violation(
          file.path,
          'dotenv-key',
          unknown.isEmpty
              ? 'read .env with a key that is not a literal'
              : 'reads ${unknown.join(', ')}, not in the allowlist',
          line: i + 1,
        ),
      );
    }
  }
  return out;
}
