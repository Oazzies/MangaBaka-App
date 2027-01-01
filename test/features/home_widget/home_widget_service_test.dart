import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/home_widget/services/home_widget_channel.dart';
import 'package:mangabaka_app/features/home_widget/services/home_widget_service.dart';
import 'package:mangabaka_app/features/home_widget/services/widget_covers.dart';
import 'package:mangabaka_app/features/profile/services/auth/library_owner.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../library/edits/lookup_harness.dart';
import 'widget_phone.dart';

/// Arrive on the first try, or never.
class _Covers extends WidgetCovers {
  final held = <String>{};
  List<String> kept = [];
  bool isOnline = true;

  @override
  Future<String?> pathOf(String url) async => held.contains(url) ? url : null;

  @override
  Future<bool> fetch(Iterable<String> urls) async {
    if (isOnline) held.addAll(urls);
    return isOnline;
  }

  @override
  Future<void> keepOnly(Iterable<String> urls) async => kept = [...urls];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final h = LookupHarness();
  late WidgetPhone phone;
  late _Covers covers;
  late HomeWidgetService service;

  setUp(() async {
    await h.setUp();
    await (await SharedPreferences.getInstance()).setString(
      LibraryOwner.ownerKey,
      'me',
    );
    LocalizationService.resetForTesting();
    await LocalizationService().init();
    await SettingsManager().setContentPreferences(const []);
    await h.crud.auth.restoreSession();
    phone = WidgetPhone()..connect();
    covers = _Covers();
    service = HomeWidgetService(
      library: h.library,
      auth: h.crud.auth,
      covers: covers,
      channel: const HomeWidgetChannel(isSupported: true),
    );
    addTearDown(service.dispose);
  });
  tearDown(h.tearDown);

  Future<void> sync(List<Map<String, Object?>> taps) =>
      h.run(() => phone.ask('sync', taps));

  Map<Object?, Object?> shown() => {
    for (final row in phone.rows.cast<Map<Object?, Object?>>())
      row['id']: row['value'],
  };

  test('a tap is saved, sent and shown', () async {
    await service.startInBackground();
    await sync([tapOn('42', value: 12)]);
    expect(h.puts, [('42', '{"progress_chapter":12}')]);
    expect(shown(), {'42': 12, '43': 10});
  });

  test('each series sends once, and only the number tapped', () async {
    await service.startInBackground();
    await sync([tapOn('42', value: 12), tapOn('43', value: 3, isVolume: true)]);
    expect(h.puts, [
      ('42', '{"progress_chapter":12}'),
      ('43', '{"progress_volume":3}'),
    ]);
  });

  test('all of them are in the library before the first answer', () async {
    await service.startInBackground();
    h.server.arrival = Completer();
    final run = sync([tapOn('42', value: 12), tapOn('43', value: 14)]);
    await pumpEventQueue();
    expect((await h.crud.entryFor('42'))?.progressChapter, 12);
    expect((await h.crud.entryFor('43'))?.progressChapter, 14);
    h.server.arrival!.complete();
    await run;
    expect(h.puts, hasLength(2));
  });

  test('without a connection it waits in the library', () async {
    await service.startInBackground();
    h.isOffline = true;
    await sync([tapOn('42', value: 12)]);
    expect(shown()['42'], 12);
    expect(await h.unsent(), ['progress_chapter']);

    h.isOffline = false;
    await h.reconnect();
    expect(h.onServer['progress_chapter'], 12);
  });

  for (final account in const ['somebody else', null]) {
    test('a tap of $account changes nothing', () async {
      await service.startInBackground();
      await sync([tapOn('42', value: 12, account: account)]);
      expect(h.puts, isEmpty);
      expect((await h.shown())['progress_chapter'], 10);
      expect(shown()['42'], 10);
    });
  }

  test('a tap of a session that ended is dropped', () async {
    await service.startInBackground();
    h.crud.storage.values.clear();
    await (await SharedPreferences.getInstance()).remove(LibraryOwner.ownerKey);
    await h.crud.auth.restoreSession();
    await sync([tapOn('42', value: 12)]);
    expect(h.puts, isEmpty);
    expect(phone.published.last['view'], 'signedOut');
  });

  test('one that could not be saved is an error for Android', () async {
    await service.startInBackground();
    await h.db.customStatement('DROP TABLE unsent_edits_table');
    await expectLater(
      sync([tapOn('42', value: 12)]),
      throwsA(isA<PlatformException>()),
    );
    expect(h.puts, isEmpty);
  });

  test('a widget that is gone gets no picture, its taps are saved', () async {
    phone.isPlaced = false;
    await service.startInBackground();
    await sync([tapOn('42', value: 12)]);
    expect(h.puts, hasLength(1));
    expect(phone.published, isEmpty);
  });

  test('a first picture is there also when Android asks early', () async {
    phone.answer = Completer();
    final start = service.startInBackground();
    final run = sync(const []);
    await pumpEventQueue();
    phone.answer!.complete();
    await (start, run).wait;
    expect(phone.published, isNotEmpty);
  });

  test('covers follow once they arrived', () async {
    await service.startInBackground();
    await sync(const []);
    Object? cover(int publish) =>
        ((phone.published[publish]['rows']! as List).first as Map)['cover'];
    expect(phone.published, hasLength(2));
    expect(cover(0), isNull);
    expect(cover(1), isNotNull);
    expect(covers.kept, isNotEmpty);

    await sync(const []);
    expect(phone.published, hasLength(3));
  });

  test('the background gives up the session and the database', () async {
    await service.startInBackground();
    await phone.ask('stop');
    await expectLater(
      h.crud.auth.getValidAccessToken(),
      throwsA(isA<AuthException>()),
    );
    await expectLater(h.db.customSelect('SELECT 1').get(), throwsA(anything));
  });

  group('in the app', () {
    test('the library is followed while a widget is there', () async {
      phone.isPlaced = false;
      await service.start(onOpen: (_) {});
      await h.run(() => h.library.updateLibraryEntryRating('42', 70));
      await Future<void>.delayed(HomeWidgetService.settleTime * 1.2);
      expect(phone.published, isEmpty);

      await phone.ask('placed', true);
      await Future<void>.delayed(HomeWidgetService.settleTime * 1.2);
      expect(shown(), {'42': 10, '43': 10});
      final before = phone.published.length;

      await h.run(
        () => h.library.updateLibraryEntryProgress('43', progressChapter: 30),
      );
      await Future<void>.delayed(HomeWidgetService.settleTime * 1.2);
      expect(phone.published.length, greaterThan(before));
      expect(shown(), {'42': 10, '43': 30});
    });

    test('a tap opens its series, also the one that started it', () async {
      phone.target = {'id': '42', 'isFinished': false};
      final opened = <String?>[];
      await service.start(onOpen: (target) => opened.add(target.seriesId));
      await phone.ask('open', {'id': '43', 'isFinished': true});
      expect(opened, ['42', '43']);
    });

    test('it starts without the widget when Android fails', () async {
      phone.isBroken = true;
      await service.start(onOpen: (_) {});
      expect(phone.published, isEmpty);
    });
  });
}
