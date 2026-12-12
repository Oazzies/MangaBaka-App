import 'package:flutter/services.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';

/// Android only: `MainActivity` forwards `ACTION_SEND` text, which app_links ignores.
class ShareIntentChannel {
  static final _logger = LoggingService.logger;
  static const _name = 'dev.oazzies.mangabaka/share';

  final MethodChannel _channel;

  ShareIntentChannel({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(_name);

  Future<String?> takeInitialShare() async {
    try {
      return await _channel.invokeMethod<String>('takeInitialShare');
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      _logger.warning(
        'ShareIntentChannel: initial share unreadable: ${e.code}',
      );
      return null;
    }
  }

  void listen(ValueChanged<String> onShare) {
    _channel.setMethodCallHandler((call) async {
      final text = call.arguments;
      if (call.method == 'share' && text is String) onShare(text);
    });
  }

  void dispose() => _channel.setMethodCallHandler(null);
}
