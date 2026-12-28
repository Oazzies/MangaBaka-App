import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:url_launcher/url_launcher.dart';

abstract final class ExternalLinks {
  static const _schemes = {'http', 'https'};

  /// Null unless [raw] is an absolute http or https URL with a host.
  static Uri? parse(String? raw) {
    if (raw == null) return null;
    final uri = Uri.tryParse(raw.trim());
    return uri != null && isAllowed(uri) ? uri : null;
  }

  static bool isAllowed(Uri uri) =>
      _schemes.contains(uri.scheme.toLowerCase()) && uri.host.isNotEmpty;

  static Future<bool> open(
    Uri uri, {
    LaunchMode mode = LaunchMode.externalApplication,
  }) async {
    if (!isAllowed(uri)) {
      LoggingService.logger.warning(
        'Refused to open a link with scheme "${uri.scheme}"',
      );
      return false;
    }
    try {
      return await launchUrl(uri, mode: mode);
    } catch (e, st) {
      LoggingService.logger.warning('Could not open an external link', e, st);
      return false;
    }
  }

  static Future<bool> openString(
    String? raw, {
    LaunchMode mode = LaunchMode.externalApplication,
  }) {
    final uri = parse(raw);
    if (uri == null) {
      LoggingService.logger.warning('Refused to open an invalid link');
      return Future.value(false);
    }
    return open(uri, mode: mode);
  }

  /// In a browser window on top of the app, so going back lands where the link was. Desktop
  /// platforms have no such window and open the browser.
  static Future<bool> openInApp(String? raw) =>
      openString(raw, mode: LaunchMode.inAppBrowserView);
}
