import 'dart:io';

import 'guard.dart';

typedef BaselineKey = (String path, String kind);

const _guardDocs = 'docs/TESTING.md#guard-tests';

/// Violations that predate a rule, per file and kind. It may only shrink.
class Baseline {
  final String id;
  final Map<BaselineKey, int> entries;

  Baseline(this.id, this.entries);

  static String pathFor(String id) => 'test/guards/baseline/$id.txt';

  static Baseline load(String id) {
    final file = File(pathFor(id));
    final entries = <BaselineKey, int>{};
    if (file.existsSync()) {
      for (final raw in file.readAsLinesSync()) {
        final line = raw.trim();
        if (line.isEmpty || line.startsWith('#')) continue;
        final parts = line.split(RegExp(r'\s+'));
        if (parts.length != 3) {
          throw FormatException('Bad baseline line in ${pathFor(id)}: $raw');
        }
        entries[(parts[0], parts[1])] = int.parse(parts[2]);
      }
    }
    return Baseline(id, entries);
  }

  /// Lowers each entry to what was [measured]; drops the ones that reached zero.
  Baseline shrinkTo(Map<BaselineKey, int> measured) => Baseline(id, {
    for (final MapEntry(:key, :value) in entries.entries)
      if ((measured[key] ?? 0) > 0)
        key: value < measured[key]! ? value : measured[key]!,
  });

  static String format(Map<BaselineKey, int> entries) {
    final keys = entries.keys.toList()
      ..sort((a, b) => '${a.$1} ${a.$2}'.compareTo('${b.$1} ${b.$2}'));
    return [
      '# Shrink only: fix the violations, then lower or delete the entry.',
      '# UPDATE_GUARD_BASELINES=1 flutter test test/guards lowers them for you.',
      for (final k in keys) '${k.$1} ${k.$2} ${entries[k]}',
    ].join('\n');
  }

  void save() {
    final file = File(pathFor(id));
    if (entries.isEmpty) {
      if (file.existsSync()) file.deleteSync();
      return;
    }
    file.writeAsStringSync('${format(entries)}\n');
  }
}

/// Compares what a guard found with its baseline.
class Ratchet {
  final Map<BaselineKey, int> measured = {};
  final Map<BaselineKey, List<Violation>> _byKey = {};
  final List<BaselineKey> added = [];
  final List<(BaselineKey, int allowed, int now)> stale = [];
  final Baseline baseline;

  Ratchet(List<Violation> found, this.baseline) {
    for (final v in found) {
      final key = (v.path, v.kind);
      measured[key] = (measured[key] ?? 0) + v.measure;
      (_byKey[key] ??= []).add(v);
    }
    for (final MapEntry(:key, value: now) in measured.entries) {
      if (now > (baseline.entries[key] ?? 0)) added.add(key);
    }
    for (final MapEntry(:key, value: allowed) in baseline.entries.entries) {
      final now = measured[key] ?? 0;
      if (now < allowed) stale.add((key, allowed, now));
    }
    added.sort((a, b) => '$a'.compareTo('$b'));
  }

  bool get isClean => added.isEmpty && stale.isEmpty;

  String describe(GuardRule rule) {
    final out = StringBuffer('${rule.summary}\nSee ${rule.doc}.\n');
    if (added.isNotEmpty) {
      out.writeln(
        '\nNew violations (fix them, or excuse one with '
        '"// ${rule.id}-ok: <why>" and say why in the PR):',
      );
      for (final key in added) {
        final allowed = baseline.entries[key];
        if (allowed != null) {
          out.writeln(
            '  ${key.$1} ${key.$2}: baseline $allowed, now ${measured[key]}',
          );
        }
        for (final v in _byKey[key]!) {
          out.writeln('  $v');
        }
      }
    }
    if (stale.isNotEmpty) {
      out.writeln(
        '\nStale baseline entries in ${Baseline.pathFor(rule.id)} '
        '(lower them, or run with UPDATE_GUARD_BASELINES=1):',
      );
      for (final (key, allowed, now) in stale) {
        out.writeln('  ${key.$1} ${key.$2}: baseline $allowed, now $now');
      }
    }
    out.writeln('\nHow guards, excuses and baselines work: $_guardDocs.');
    return out.toString();
  }
}
