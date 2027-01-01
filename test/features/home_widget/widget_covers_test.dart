import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/home_widget/services/widget_covers.dart';

void main() {
  const a = 'https://cdn.example/a.jpg';
  const b = 'https://cdn.example/b.jpg';
  late Directory folder;
  late WidgetCovers covers;
  late List<String> asked;
  late http.Response Function(String url) answer;

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    folder = await Directory.systemTemp.createTemp('widget_covers');
    addTearDown(() => folder.delete(recursive: true));
    covers = WidgetCovers(support: () async => folder);
    asked = [];
    answer = (_) => http.Response('cover', 200);
  });

  Future<bool> fetch(List<String> urls) => http.runWithClient(
    () => covers.fetch(urls),
    () => MockClient((r) async {
      asked.add('${r.url}');
      return answer('${r.url}');
    }),
  );

  test('a cover is there once it was fetched', () async {
    expect(await covers.pathOf(a), isNull);
    expect(await fetch([a, a]), isTrue);
    expect(asked, [a]);
    expect(await File((await covers.pathOf(a))!).readAsString(), 'cover');
    expect(await covers.pathOf(b), isNull);
  });

  test('one that fails does not hold back the others', () async {
    answer = (url) => url == a
        ? throw const SocketException('offline')
        : http.Response('cover', 200);
    expect(await fetch([a, b]), isTrue);
    expect(await covers.pathOf(a), isNull);
    expect(await covers.pathOf(b), isNotNull);
  });

  for (final (what, response) in [
    ('an error', http.Response('gone', 404)),
    ('nothing', http.Response('', 200)),
    ('too much', http.Response.bytes(List.filled((4 << 20) + 1, 0), 200)),
  ]) {
    test('$what is no cover', () async {
      answer = (_) => response;
      expect(await fetch([a]), isFalse);
      expect(await covers.pathOf(a), isNull);
    });
  }

  test('only asks over https', () async {
    expect(await fetch(['http://cdn.example/a.jpg', 'a.jpg', '']), isFalse);
    expect(asked, isEmpty);
  });

  test('drops the covers of series that left', () async {
    await covers.keepOnly(const []);
    await fetch([a, b]);
    await covers.keepOnly([b]);
    expect(await covers.pathOf(a), isNull);
    expect(await covers.pathOf(b), isNotNull);
  });
}
