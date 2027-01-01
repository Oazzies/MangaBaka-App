import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/home_widget/models/widget_snapshot.dart';
import 'package:mangabaka_app/features/home_widget/models/widget_tap.dart';

/// Talks to `WidgetBridge.kt`.
class HomeWidgetChannel {
  const HomeWidgetChannel({bool? isSupported}) : _isSupported = isSupported;

  static const channel = MethodChannel('dev.oazzies.mangabaka/home_widget');
  static final _logger = LoggingService.logger;

  final bool? _isSupported;
  bool get isSupported => _isSupported ?? Platform.isAndroid;

  /// Completes once no background run uses the sign-in or the database any more, and from then on
  /// none starts while the app is open. Never throws: the app has to start without it too.
  Future<void> attach() async {
    if (!isSupported) return;
    try {
      await channel.invokeMethod<void>('attach');
    } catch (e, st) {
      _logger.severe('The home screen widget could not be attached', e, st);
    }
  }

  /// Tells that [listen] was called. What was tapped until now follows at once.
  Future<({bool isPlaced, WidgetTarget? target})> ready() async {
    final start = await channel.invokeMapMethod<String, Object?>('ready');
    return (
      isPlaced: start?['isPlaced'] == true,
      target: WidgetTarget.fromMap(start?['target']),
    );
  }

  Future<void> publish(WidgetSnapshot snapshot) =>
      channel.invokeMethod<void>('publish', jsonEncode(snapshot.toJson()));

  void listen({
    required Future<void> Function(List<WidgetTap> taps) onSync,
    void Function(bool isPlaced)? onPlaced,
    void Function(WidgetTarget target)? onOpen,
    Future<void> Function()? onStop,
  }) => channel.setMethodCallHandler((call) async {
    switch (call.method) {
      case 'sync':
        await onSync([
          for (final raw in call.arguments as List) ?WidgetTap.fromMap(raw),
        ]);
      case 'placed':
        onPlaced?.call(call.arguments == true);
      case 'open':
        final target = WidgetTarget.fromMap(call.arguments);
        if (target != null) onOpen?.call(target);
      case 'stop':
        await onStop?.call();
      default:
        throw MissingPluginException(call.method);
    }
  });
}
