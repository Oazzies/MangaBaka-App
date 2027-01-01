import 'dart:math' as math;

import 'package:mangabaka_app/features/activity/models/activity_card.dart';

typedef ReadingMonth = ({DateTime month, num chapters, num volumes});

/// One entry per month from [first] to [last], both included, starting at the first month that
/// has any reading. Empty when none has.
List<ReadingMonth> readingPerMonth(
  Iterable<ActivitySeriesCard> cards, {
  required DateTime first,
  required DateTime last,
}) {
  final count = (last.year - first.year) * 12 + last.month - first.month + 1;
  final dated = [
    for (final card in cards)
      if (card.endedAt ?? card.startedAt case final at?)
        (at: at.toLocal(), card: card),
  ]..sort((a, b) => a.at.compareTo(b.at));

  final bySeries = <String, ({_Tally chapters, _Tally volumes})>{};
  for (final (:at, :card) in dated) {
    final month = (at.year - first.year) * 12 + at.month - first.month;
    final own = bySeries[card.series.id] ??= (
      chapters: _Tally(count),
      volumes: _Tally(count),
    );
    own.chapters.add(month, card.chapter, state: card.state?.to);
    own.volumes.add(month, card.volume, state: card.state?.to);
  }

  final months = [
    for (var i = 0; i < count; i++)
      (
        month: DateTime(first.year, first.month + i),
        chapters: bySeries.values.fold<num>(
          0,
          (sum, s) => sum + s.chapters.months[i],
        ),
        volumes: bySeries.values.fold<num>(
          0,
          (sum, s) => sum + s.volumes.months[i],
        ),
      ),
  ];
  final start = months.indexWhere((m) => m.chapters > 0 || m.volumes > 0);
  return start < 0 ? const [] : months.sublist(start);
}

/// What one series added to each month, its changes fed in oldest first.
class _Tally {
  final List<num> months;

  /// Marked for a reread that has not moved the progress yet.
  bool _restarting = false;

  _Tally(int count) : months = List.filled(count, 0);

  void add(int month, ActivityChange<num>? change, {required String? state}) {
    if (state != null) _restarting = state == 'rereading';
    if (change == null) return;
    final restarting = _restarting;
    _restarting = false;
    final to = change.to ?? 0;
    final from = change.from ?? 0;
    // Cleared progress says nothing about what was read.
    if (to == 0 || month < 0 || month >= months.length) return;
    if (to >= from || restarting) {
      months[month] += to >= from ? to - from : to;
      return;
    }
    // Any other step down is a correction: it takes back what was counted, newest first.
    num left = from - to;
    for (var i = month; i >= 0 && left > 0; i--) {
      final taken = math.min(left, months[i]);
      months[i] -= taken;
      left -= taken;
    }
  }
}
