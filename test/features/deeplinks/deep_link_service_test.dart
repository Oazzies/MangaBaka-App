import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/deeplinks/deep_link_service.dart';
import 'package:mangabaka_app/features/source_lookup/services/source_lookup_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Like the plugin: the launch link is both the initial link and the stream's first event.
class _FakeLinks implements AppLinks {
  _FakeLinks(this.launch);

  final Uri launch;
  final later = StreamController<Uri>();

  @override
  Future<Uri?> getInitialLink() async => launch;

  @override
  Stream<Uri> get uriLinkStream async* {
    yield launch;
    yield* later.stream;
  }

  Future<void> close() => later.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<String> handled;
  late StreamSubscription<LogRecord> logs;
  late DeepLinkService service;
  late _FakeLinks links;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SettingsManager().init();
    await SettingsManager().setOpenLinksInApp(true);
    handled = [];
    logs = Logger.root.onRecord.listen((r) {
      const prefix = 'DeepLinkService: handling link: ';
      if (r.message.startsWith(prefix)) {
        handled.add(r.message.substring(prefix.length));
      }
    });
    links = _FakeLinks(Uri.parse('mangabaka://series/2'));
    service = DeepLinkService(
      sourceLookup: SourceLookupService(),
      links: links,
    );
  });

  tearDown(() async {
    service.dispose();
    await logs.cancel();
    await links.close();
  });

  test('the link that launched the app is handled once', () async {
    await service.listen();
    await pumpEventQueue();

    expect(handled, ['mangabaka://series/2']);
  });

  test('links that arrive later are still handled', () async {
    await service.listen();
    links.later.add(Uri.parse('mangabaka://series/145'));
    await pumpEventQueue();

    expect(handled, ['mangabaka://series/2', 'mangabaka://series/145']);
  });

  test('a link with a broken escape counts as one the app has no screen for',
      () async {
    final unsupported = <String>[];
    final sub = Logger.root.onRecord.listen((r) {
      if (r.message.contains('no handler for link')) unsupported.add(r.message);
    });
    addTearDown(sub.cancel);
    final level = Logger.root.level;
    Logger.root.level = Level.ALL;
    addTearDown(() => Logger.root.level = level);

    await service.listen();
    links.later.add(Uri.parse('https://mangabaka.org/u/%FF'));
    await pumpEventQueue();

    expect(unsupported, hasLength(1));
  });
}
