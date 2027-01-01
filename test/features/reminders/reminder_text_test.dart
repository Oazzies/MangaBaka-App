import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/home/models/upcoming_release.dart';
import 'package:mangabaka_app/features/home/models/upcoming_series.dart';
import 'package:mangabaka_app/features/reminders/models/release_reminder.dart';
import 'package:mangabaka_app/features/reminders/services/reminder_text.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';
import 'package:shared_preferences/shared_preferences.dart';

ReminderVolume _volume(
  int series, {
  String volume = '5',
  String edition = 'Standard Edition',
  bool hide = false,
}) => ReminderVolume(
  release: UpcomingRelease([
    SeriesWork(
      id: '$series-$volume',
      seriesId: series,
      seriesTitle: 'Series $series',
      subTitle: '',
      countType: '',
      releaseDate: '2099-01-05',
      sequenceString: volume,
      pages: 0,
      edition: edition,
    ),
  ]),
  series: UpcomingSeries(id: '$series'),
  hideTitle: hide,
);

ReminderText _textOf(List<ReminderVolume> volumes) => ReminderText.of(
  ReleaseReminder(day: DateTime(2099, 1, 5), volumes: volumes),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalizationService().init();
  });

  test('one volume is titled after its series', () {
    final text = _textOf([_volume(1)]);
    expect(text.title, 'Series 1');
    expect(text.body, 'Volume 5 is out');
  });

  test('a release without a number, and a special edition', () {
    expect(_textOf([_volume(1, volume: '')]).body, 'A new release is out');
    expect(
      _textOf([_volume(1, edition: '3-in-1 Edition')]).body,
      'Volume 5 is out (3-in-1 Edition)',
    );
  });

  test('a hidden series is never named', () {
    final text = _textOf([_volume(1, hide: true)]);
    expect(text.title, 'A series in your library');
    expect(text.body, 'Volume 5 is out');
  });

  test('several volumes are counted and listed', () {
    final text = _textOf([
      _volume(1),
      _volume(2, volume: '12'),
      _volume(3, edition: 'Omnibus Edition'),
    ]);
    expect(text.title, '3 new volumes are out');
    expect(text.lines, [
      'Series 1 Vol. 5',
      'Series 2 Vol. 12',
      'Series 3 Vol. 5 (Omnibus Edition)',
    ]);
    expect(text.body, text.lines.join(', '));
  });

  test('hidden series come last, counted per series', () {
    expect(_textOf([_volume(1, hide: true), _volume(2)]).lines, [
      'Series 2 Vol. 5',
      'A series in your library',
    ]);
    expect(
      _textOf([
        _volume(1, hide: true),
        _volume(1, volume: '6', hide: true),
        _volume(3, hide: true),
        _volume(2),
      ]).lines,
      ['Series 2 Vol. 5', '2 series in your library'],
    );
  });
}
