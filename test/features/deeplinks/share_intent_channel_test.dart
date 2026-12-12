import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/deeplinks/services/share_intent_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('test/share');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('takes the share the activity launched with', () async {
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return 'https://anilist.co/manga/1';
    });

    final share = ShareIntentChannel(channel: channel);

    expect(await share.takeInitialShare(), 'https://anilist.co/manga/1');
    expect(calls, ['takeInitialShare']);
  });

  test('no platform side means no share', () async {
    final share = ShareIntentChannel(channel: channel);
    expect(await share.takeInitialShare(), isNull);
  });

  test('a platform error means no share', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => throw PlatformException(code: 'boom'),
    );
    expect(
      await ShareIntentChannel(channel: channel).takeInitialShare(),
      isNull,
    );
  });

  test('delivers shares that arrive while running', () async {
    final received = <String>[];
    final share = ShareIntentChannel(channel: channel)..listen(received.add);

    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(const MethodCall('share', 'hello')),
      (_) {},
    );

    expect(received, ['hello']);
    share.dispose();
  });

  test('ignores other calls and non-text arguments', () async {
    final received = <String>[];
    ShareIntentChannel(channel: channel).listen(received.add);

    for (final call in const [
      MethodCall('other', 'x'),
      MethodCall('share', 4),
    ]) {
      await messenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(call),
        (_) {},
      );
    }

    expect(received, isEmpty);
  });
}
