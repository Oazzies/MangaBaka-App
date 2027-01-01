import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Covers as files of their own: the image cache of the app may drop its copy at any time.
class WidgetCovers {
  WidgetCovers({Future<Directory> Function()? support})
    : _support = support ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _support;
  static final _logger = LoggingService.logger;
  static const _timeout = Duration(seconds: 10);
  static const _maxBytes = 4 << 20;

  Future<Directory> _folder() async =>
      Directory(p.join((await _support()).path, 'home_widget'));

  static String _name(String url) => '${sha1.convert(utf8.encode(url))}';

  Future<String?> pathOf(String url) async {
    final file = File(p.join((await _folder()).path, _name(url)));
    return await file.exists() ? file.path : null;
  }

  /// Returns whether one arrived. One that fails is tried again with the next change.
  Future<bool> fetch(Iterable<String> urls) async {
    final client = http.Client();
    try {
      final arrived = await Future.wait([
        for (final url in urls.toSet()) _fetchOne(client, url),
      ]);
      return arrived.contains(true);
    } finally {
      client.close();
    }
  }

  Future<bool> _fetchOne(http.Client client, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.isScheme('https')) return false;
    try {
      final response = await client
          .get(uri, headers: {'User-Agent': AppConstants.userAgent})
          .timeout(_timeout);
      final bytes = response.bodyBytes;
      if (response.statusCode != 200 ||
          bytes.isEmpty ||
          bytes.length > _maxBytes) {
        return false;
      }
      final folder = await (await _folder()).create(recursive: true);
      final path = p.join(folder.path, _name(url));
      // Android may read it at any moment, so it appears whole or not at all.
      await File('$path.part').writeAsBytes(bytes);
      await File('$path.part').rename(path);
      return true;
    } catch (e) {
      _logger.fine('A cover for the home screen widget did not arrive: $e');
      return false;
    }
  }

  Future<void> keepOnly(Iterable<String> urls) async {
    final folder = await _folder();
    if (!await folder.exists()) return;
    final names = {for (final url in urls) _name(url)};
    await for (final file in folder.list()) {
      if (names.contains(p.basename(file.path))) continue;
      try {
        await file.delete();
      } on FileSystemException catch (e) {
        _logger.fine('An old cover could not be deleted: $e');
      }
    }
  }
}
