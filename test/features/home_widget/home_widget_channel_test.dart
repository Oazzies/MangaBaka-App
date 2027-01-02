import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/home_widget/models/widget_tap.dart';
import 'package:mangabaka_app/features/home_widget/services/home_widget_channel.dart';

import 'widget_phone.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = HomeWidgetChannel(isSupported: true);
  late WidgetPhone phone;

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    phone = WidgetPhone()..connect();
  });

  test('the app starts, also when attaching fails', () async {
    await channel.attach();
    phone.isBroken = true;
    await channel.attach();
    expect(phone.calls, ['attach', 'attach']);
  });

  test('nothing is asked where there is no widget', () async {
    await const HomeWidgetChannel(isSupported: false).attach();
    expect(phone.calls, isEmpty);
  });

  test('says whether a widget is there and where a tap on it leads', () async {
    var start = await channel.ready();
    expect(start.isPlaced, isTrue);
    expect(start.target, isNull);

    phone.target = {'id': '7', 'isFinished': true};
    start = await channel.ready();
    expect(start.target!.seriesId, '7');
    expect(start.target!.isFinished, isTrue);
  });

  test('passes on what Android asks', () async {
    final taps = <WidgetTap>[];
    final heard = <Object?>[];
    channel.listen(
      onSync: (all) async => taps.addAll(all),
      onPlaced: heard.add,
      onOpen: (target) => heard.add(target.seriesId),
      onStop: () async => heard.add('stop'),
    );
    await phone.ask('sync', [
      tapOn('7', value: 12),
      {'id': 7},
      tapOn('8', value: 3, isVolume: true),
    ]);
    await phone.ask('placed', true);
    await phone.ask('open', {'id': '9', 'isFinished': false});
    await phone.ask('open', {'id': null, 'isFinished': false});
    await phone.ask('stop');

    expect(taps.map((t) => (t.seriesId, t.account, t.isVolume, t.value)), [
      ('7', 'me', false, 12),
      ('8', 'me', true, 3),
    ]);
    expect(heard, [true, '9', null, 'stop']);
  });

  test('a failed save reaches Android as an error', () async {
    channel.listen(onSync: (_) => throw StateError('no database'));
    await expectLater(
      phone.ask('sync', [tapOn('7', value: 12)]),
      throwsA(isA<PlatformException>()),
    );
  });
}
