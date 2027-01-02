import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/home_widget/services/home_widget_channel.dart';

/// The Android side: keeps what is published, and asks what the real one asks.
class WidgetPhone {
  WidgetPhone({this.isPlaced = true, this.target});

  bool isPlaced;
  Map<String, Object?>? target;
  bool isBroken = false;

  /// Holds back the answer to `ready`, which other calls may overtake.
  Completer<void>? answer;
  final calls = <String>[];
  final published = <Map<String, Object?>>[];

  static const _codec = StandardMethodCodec();

  TestDefaultBinaryMessenger get _messenger =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  void connect() {
    _messenger.setMockMethodCallHandler(HomeWidgetChannel.channel, (
      call,
    ) async {
      calls.add(call.method);
      if (isBroken) throw PlatformException(code: 'broken');
      if (call.method == 'publish') {
        published.add((jsonDecode(call.arguments as String) as Map).cast());
      }
      if (call.method != 'ready') return null;
      await answer?.future;
      return {'isPlaced': isPlaced, 'target': target};
    });
    addTearDown(() {
      _messenger.setMockMethodCallHandler(HomeWidgetChannel.channel, null);
      HomeWidgetChannel.channel.setMethodCallHandler(null);
    });
  }

  /// Throws a [PlatformException] when Dart answers with an error.
  Future<void> ask(String method, [Object? arguments]) async {
    ByteData? reply;
    await _messenger.handlePlatformMessage(
      HomeWidgetChannel.channel.name,
      _codec.encodeMethodCall(MethodCall(method, arguments)),
      (data) => reply = data,
    );
    final answer = reply;
    if (answer == null) throw MissingPluginException(method);
    _codec.decodeEnvelope(answer);
  }

  List<Object?> get rows => published.last['rows']! as List<Object?>;
}

Map<String, Object?> tapOn(
  String id, {
  required int value,
  String? account = 'me',
  bool isVolume = false,
}) => {'id': id, 'account': account, 'isVolume': isVolume, 'value': value};
