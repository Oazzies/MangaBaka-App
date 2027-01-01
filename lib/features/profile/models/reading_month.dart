import 'package:mangabaka_app/features/activity/models/activity_card.dart';

typedef ReadingAmount = ({num chapters, num volumes});

typedef ReadingMonth = ({DateTime month, num chapters, num volumes});

ReadingAmount readingIn(ActivitySeriesCard card) {
  final reread = card.state?.to == 'rereading';
  return (
    chapters: _added(card.chapter, reread: reread),
    volumes: _added(card.volume, reread: reread),
  );
}

/// Cleared progress and a restarted reread take no reading back; any other step down is a
/// correction and does.
num _added(ActivityChange<num>? change, {required bool reread}) {
  final to = change?.to ?? 0;
  if (to == 0) return 0;
  final from = change?.from ?? 0;
  return reread && to < from ? to : to - from;
}

/// One entry per month from [first] to [last], both included, starting at the first month that
/// has any reading. Empty when none has.
List<ReadingMonth> readingPerMonth(
  Iterable<ActivitySeriesCard> cards, {
  required DateTime first,
  required DateTime last,
}) {
  final count = (last.year - first.year) * 12 + last.month - first.month + 1;
  final chapters = List<num>.filled(count, 0);
  final volumes = List<num>.filled(count, 0);
  for (final card in cards) {
    final at = (card.endedAt ?? card.startedAt)?.toLocal();
    if (at == null) continue;
    final i = (at.year - first.year) * 12 + at.month - first.month;
    if (i < 0 || i >= count) continue;
    final read = readingIn(card);
    chapters[i] += read.chapters;
    volumes[i] += read.volumes;
  }
  final months = [
    for (var i = 0; i < count; i++)
      (
        month: DateTime(first.year, first.month + i),
        chapters: chapters[i] < 0 ? 0 : chapters[i],
        volumes: volumes[i] < 0 ? 0 : volumes[i],
      ),
  ];
  final start = months.indexWhere((m) => m.chapters > 0 || m.volumes > 0);
  return start < 0 ? const [] : months.sublist(start);
}
