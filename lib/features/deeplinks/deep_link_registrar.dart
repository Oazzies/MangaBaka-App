import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:win32_registry/win32_registry.dart';

class DeepLinkRegistrar {
  static final _logger = LoggingService.logger;

  static Future<void> registerWindows(String scheme) async {
    try {
      final appPath = Platform.resolvedExecutable;
      final regKeyPath = 'Software\\Classes\\$scheme';
      final command = '"$appPath" "%1"';

      if (_windowsCommand(regKeyPath) == command) return;

      _logger.info('DeepLinkService: registering $scheme:// on Windows');

      final key = CURRENT_USER.create(regKeyPath);
      key.setValue('', RegistryValue.string('URL:MangaBaka'));
      key.setValue('URL Protocol', RegistryValue.string(''));

      final commandKey = key.create('shell\\open\\command');
      commandKey.setValue('', RegistryValue.string(command));

      commandKey.close();
      key.close();

      _logger.info('DeepLinkService: Windows protocol registration done');
    } catch (e) {
      _logger.warning(
        'DeepLinkService: Windows protocol registration failed: $e',
      );
    }
  }

  static String? _windowsCommand(String regKeyPath) {
    try {
      final key = CURRENT_USER.open('$regKeyPath\\shell\\open\\command');
      try {
        final value = key.getValue('');
        return value is StringValue ? value.value : null;
      } finally {
        key.close();
      }
    } catch (e) {
      _logger.fine('DeepLinkService: Windows registry lookup skipped: $e');
      return null;
    }
  }

  static const _linuxSchemes = {'mangabaka', 'dev.oazzies.mangabaka'};

  /// One desktop entry covers deep links and the OAuth redirect, so both callers write the same file.
  static Future<void> registerLinux(String scheme) async {
    try {
      final homeDir = Platform.environment['HOME'];
      if (homeDir == null) return;

      final appDir = Directory('$homeDir/.local/share/applications');
      final schemes = {..._linuxSchemes, scheme, ?_redirectScheme()};
      // An AppImage runs from a temporary mount; only $APPIMAGE survives a restart.
      final execPath =
          Platform.environment['APPIMAGE'] ?? Platform.resolvedExecutable;
      _installLinuxIcon(homeDir);

      final changed = await writeIfChanged(
        File('${appDir.path}/mangabaka.desktop'),
        linuxDesktopEntry(execPath: execPath, schemes: schemes),
      );
      if (!changed) return;

      for (final s in schemes) {
        await Process.run('xdg-mime', [
          'default',
          'mangabaka.desktop',
          'x-scheme-handler/$s',
        ]);
      }
      await Process.run('update-desktop-database', [appDir.path]);

      _logger.info('DeepLinkService: Linux protocol registration done');
    } catch (e) {
      _logger.warning(
        'DeepLinkService: Linux protocol registration failed: $e',
      );
    }
  }

  static String? _redirectScheme() {
    try {
      final raw = dotenv.env['MANGABAKA_APP_REDIRECT_URI'];
      final scheme = raw == null ? '' : Uri.tryParse(raw)?.scheme ?? '';
      return scheme.isEmpty ? null : scheme;
    } catch (_) {
      // dotenv throws when .env was never loaded.
      return null;
    }
  }

  @visibleForTesting
  static String linuxDesktopEntry({
    required String execPath,
    required Set<String> schemes,
  }) {
    final mimeTypes = (schemes.toList()..sort())
        .map((s) => 'x-scheme-handler/$s;')
        .join();
    return '''
[Desktop Entry]
Type=Application
Name=MangaBaka
Exec="$execPath" %u
Icon=mangabaka
Terminal=false
Categories=Utility;Network;Viewer;
MimeType=$mimeTypes
StartupWMClass=dev.oazzies.mangabaka_app
''';
  }

  /// False when [file] already holds [contents], so callers can skip re-registering.
  @visibleForTesting
  static Future<bool> writeIfChanged(File file, String contents) async {
    if (file.existsSync() && await file.readAsString() == contents) {
      return false;
    }
    await file.parent.create(recursive: true);
    await file.writeAsString(contents);
    return true;
  }

  static void _installLinuxIcon(String homeDir) {
    final iconDir = Directory('$homeDir/.local/share/icons/hicolor/512x512/apps');
    final targetIcon = File('${iconDir.path}/mangabaka.png');
    if (targetIcon.existsSync()) return;
    final exeDir = File(Platform.resolvedExecutable).parent;
    final assetIcon = File(
      '${exeDir.path}/data/flutter_assets/assets/mangabaka512.png',
    );
    if (!assetIcon.existsSync()) return;
    try {
      iconDir.createSync(recursive: true);
      assetIcon.copySync(targetIcon.path);
    } catch (e) {
      _logger.warning('DeepLinkService: failed to copy desktop icon: $e');
    }
  }
}
