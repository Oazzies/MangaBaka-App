import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/reminders/models/release_reminder.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';

/// Worded to stay true when a device shows it late.
class ReminderText {
  final String title;

  /// One line per volume; a single volume has one.
  final List<String> lines;

  const ReminderText._(this.title, this.lines);

  String get body => lines.join(', ');

  factory ReminderText.of(ReleaseReminder reminder) {
    if (reminder.volumes.length == 1) {
      final only = reminder.volumes.single;
      return ReminderText._(
        only.hideTitle ? _text('release_reminder_hidden') : only.title,
        [_single(only.release.work)],
      );
    }
    final hidden = {
      for (final v in reminder.volumes)
        if (v.hideTitle) v.series.id,
    }.length;
    return ReminderText._(
      _text(
        'release_reminder_count',
      ).replaceAll('{count}', '${reminder.volumes.length}'),
      [
        for (final v in reminder.volumes)
          if (!v.hideTitle) _listed(v),
        if (hidden == 1) _text('release_reminder_hidden'),
        if (hidden > 1)
          _text(
            'release_reminder_hidden_count',
          ).replaceAll('{count}', '$hidden'),
      ],
    );
  }

  static String _text(String key) => LocalizationService().translate(key);

  static String _single(SeriesWork work) => [
    if (work.sequenceString.isEmpty)
      _text('release_reminder_release')
    else
      _text(
        'release_reminder_volume',
      ).replaceAll('{volume}', work.sequenceString),
    ..._edition(work),
  ].join(' ');

  static String _listed(ReminderVolume volume) {
    final work = volume.release.work;
    return [
      volume.title,
      if (work.sequenceString.isNotEmpty)
        '${_text('abbr_volume')} ${work.sequenceString}',
      ..._edition(work),
    ].join(' ');
  }

  static List<String> _edition(SeriesWork work) => [
    if (work.edition.isNotEmpty && work.edition != _standardEdition)
      '(${work.edition})',
  ];

  static const String _standardEdition = 'Standard Edition';
}
