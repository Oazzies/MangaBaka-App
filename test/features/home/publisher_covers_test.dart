import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/home/services/publisher_covers.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fixtures.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
  });

  final series = [Series.fromSimilarJson(Fixtures.seriesJson(1))];

  test('one request per publisher, and the answer is kept', () async {
    var asked = 0;
    final covers = PublisherCovers((_) async {
      asked++;
      return series;
    });
    expect(covers.peek('35'), isNull);
    await Future.wait([covers.load('35'), covers.load('35')]);
    await covers.load('35');
    expect(asked, 1);
    expect(covers.peek('35'), series);
  });

  test('no more than three are asked for at a time', () async {
    final answers = <String, Completer<List<Series>>>{};
    final covers = PublisherCovers((id) => (answers[id] = Completer()).future);
    final all = [for (var i = 0; i < 5; i++) covers.load('$i')];
    await pumpEventQueue();
    expect(answers.keys, ['0', '1', '2']);

    answers['1']!.complete(series);
    await pumpEventQueue();
    expect(answers.keys, ['0', '1', '2', '3']);
    for (final id in ['0', '2', '3']) {
      answers[id]!.complete(series);
    }
    await pumpEventQueue();
    answers['4']!.complete(series);
    expect(await Future.wait(all), everyElement(series));
  });

  test('a failure shows no covers and is tried again later', () async {
    var fail = true;
    final covers = PublisherCovers((_) async {
      if (fail) throw TimeoutException('offline');
      return series;
    });
    expect(await covers.load('35'), isEmpty);
    fail = false;
    expect(await covers.load('35'), series);
  });

  test('another content preference asks again', () async {
    final covers = PublisherCovers((_) async => series);
    await covers.load('35');
    await SettingsManager().setContentPreferences(['safe']);
    expect(covers.peek('35'), isNull);
  });
}
