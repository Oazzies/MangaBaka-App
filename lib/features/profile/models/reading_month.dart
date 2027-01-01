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

  /// Marked for a reread that has not started over yet.
  bool _restarting = false;

  /// The level before the last step down, and what that step took from which month.
  ({num level, Map<int, num> taken})? _stepDown;

  _Tally(int count) : months = List.filled(count, 0);

  void add(int month, ActivityChange<num>? change, {required String? state}) {
    if (state != null) _restarting = state == 'rereading';
    if (change == null) return;
    final to = change.to ?? 0;
    final from = change.from ?? 0;
    final stepDown = _stepDown;
    _stepDown = null;

    if (to < from) {
      if (_restarting) {
        _count(month, to);
      } else {
        // Cleared progress says nothing about what was read; any other step down corrects it.
        final taken = to == 0 ? <int, num>{} : _takeBack(from - to, month);
        _stepDown = (level: from, taken: taken);
      }
      _restarting = false;
      return;
    }

    // Finishing and marking the reread share one card; that reread still has to start over.
    _restarting = _restarting && state != null && from > 0;
    if (stepDown != null && to >= stepDown.level) {
      // Back where it was, so the step down was the mistake.
      stepDown.taken.forEach(_count);
      _count(month, to - stepDown.level);
    } else {
      _count(month, to - from);
    }
  }

  void _count(int month, num amount) {
    if (month >= 0 && month < months.length) months[month] += amount;
  }

  /// Newest month first, and never more than was counted. Only from [month] and the one before:
  /// what was read longer ago was read, so going back from there is starting over.
  Map<int, num> _takeBack(num amount, int month) {
    final taken = <int, num>{};
    var left = amount;
    final oldest = math.max(month - 1, 0);
    for (
      var i = math.min(month, months.length - 1);
      i >= oldest && left > 0;
      i--
    ) {
      final part = math.min(left, months[i]);
      if (part <= 0) continue;
      months[i] -= part;
      taken[i] = part;
      left -= part;
    }
    return taken;
  }
}
