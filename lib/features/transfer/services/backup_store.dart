import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/transfer/models/account_snapshot.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/models/import_record.dart';
import 'package:mangabaka_app/features/transfer/services/backup_format.dart';
import 'package:path/path.dart' as p;

/// Library backups in the app's own folder, one set per account so they never mix.
class BackupStore {
  BackupStore({
    required Future<Directory> Function() root,
    required Future<String> Function() owner,
    DateTime Function()? now,
  }) : _root = root,
       _owner = owner,
       _now = now ?? DateTime.now;

  static const int keep = 10;
  static const _meta = '.meta.json';
  static final _logger = LoggingService.logger;

  final Future<Directory> Function() _root;
  final Future<String> Function() _owner;
  final DateTime Function() _now;

  Future<Directory> _folder() async {
    final owner = sha256.convert(utf8.encode(await _owner())).toString();
    final root = await _root();
    return Directory(
      p.join(root.path, 'library_backups', owner.substring(0, 16)),
    ).create(recursive: true);
  }

  /// Returns only once the file is on disk and reads back as the same library. The backup of
  /// [undoing] stays, however old it is.
  Future<BackupInfo> save(
    AccountSnapshot account, {
    required BackupReason reason,
    Map<int, Series> series = const {},
    String? undoing,
  }) async {
    try {
      final folder = await _folder();
      final at = _now();
      final id = _freeId(folder, at);
      final text = BackupFormat.write(account, at: at, series: series);
      await _write(File(p.join(folder.path, '$id.json')), text);
      _check(
        await File(p.join(folder.path, '$id.json')).readAsString(),
        account,
      );
      final info = BackupInfo(
        id: id,
        at: at,
        reason: reason,
        entries: account.entries.length,
      );
      await _writeMeta(folder, info);
      await _prune(folder, undoing: undoing);
      _logger.info('Saved a library backup of ${info.entries} entries');
      return info;
    } catch (e, st) {
      _logger.severe('Could not save a library backup', e, st);
      throw const TransferException('import_backup_failed');
    }
  }

  static void _check(String text, AccountSnapshot account) {
    final saved = BackupFormat.read(text);
    final complete =
        saved.entries.length == account.entries.length &&
        saved.lists.length == account.lists.length &&
        account.entries.values.every((e) => e.sameContent(saved[e.seriesId]));
    if (!complete) throw const FormatException('the backup is not complete');
  }

  static String _freeId(Directory folder, DateTime at) {
    final base = at
        .toUtc()
        .toIso8601String()
        .split('.')
        .first
        .replaceAll(':', '-');
    var id = base;
    for (var n = 2; File(p.join(folder.path, '$id.json')).existsSync(); n++) {
      id = '${base}_$n';
    }
    return id;
  }

  /// The rename makes the file appear whole or not at all.
  static Future<void> _write(File target, String text) async {
    final part = File('${target.path}.part');
    await part.writeAsString(text, flush: true);
    await part.rename(target.path);
  }

  Future<void> _writeMeta(
    Directory folder,
    BackupInfo info, {
    ImportRecord? record,
    bool undone = false,
  }) => _write(
    File(p.join(folder.path, '${info.id}$_meta')),
    jsonEncode({
      'at': info.at.toUtc().toIso8601String(),
      'reason': info.reason.name,
      'entries': info.entries,
      'undone': undone,
      'record': ?record?.toJson(),
    }),
  );

  Future<void> saveRecord(String id, ImportRecord record) async {
    try {
      final folder = await _folder();
      await _writeMeta(
        folder,
        _info(id, await _readMeta(folder, id)),
        record: record,
      );
    } catch (e, st) {
      _logger.severe('Could not save the import record', e, st);
      throw const TransferException('import_backup_failed');
    }
  }

  Future<void> markUndone(String id) async {
    final folder = await _folder();
    final meta = await _readMeta(folder, id);
    await _writeMeta(
      folder,
      _info(id, meta),
      record: _record(meta),
      undone: true,
    );
    await _prune(folder);
  }

  Future<ImportRecord?> record(String id) async =>
      _record(await _readMeta(await _folder(), id));

  Future<DateTime> madeAt(String id) async =>
      _info(id, await _readMeta(await _folder(), id)).at;

  Future<LaterChanges> since(String id) async {
    final written = <PlannedWrite>[];
    final merged = <int, int>{};
    final undone = <int>{};
    for (final later in (await list()).takeWhile((b) => b.id != id)) {
      final done = await record(later.id);
      if (done == null) continue;
      if (later.canUndo) written.addAll(done.writes);
      for (final MapEntry(key: old, value: into) in done.merged.entries) {
        // Only the last try can have taken the old entry out.
        if (merged.containsKey(old)) continue;
        merged[old] = into;
        final wrote = done.writes.any((w) => w.seriesId == into);
        if (wrote && !later.canUndo) undone.add(old);
      }
    }
    return (written: written, merged: merged, undone: undone);
  }

  static ImportRecord? _record(Map<String, dynamic> meta) =>
      switch (meta['record']) {
        final Map<String, dynamic> json => ImportRecord.fromJson(json),
        _ => null,
      };

  static bool _didSomething(Object? record) =>
      record is Map &&
      ((record['writes'] as List).isNotEmpty ||
          (record['created_lists'] as List).isNotEmpty);

  static BackupInfo _info(String id, Map<String, dynamic> meta) => BackupInfo(
    id: id,
    at: DateTime.parse(meta['at'] as String).toLocal(),
    reason: BackupReason.values.byName(meta['reason'] as String),
    entries: meta['entries'] as int,
    canUndo: _didSomething(meta['record']) && meta['undone'] != true,
  );

  static Future<Map<String, dynamic>> _readMeta(
    Directory folder,
    String id,
  ) async =>
      jsonDecode(await File(p.join(folder.path, '$id$_meta')).readAsString())
          as Map<String, dynamic>;

  /// Newest first.
  Future<List<BackupInfo>> list() async {
    final folder = await _folder();
    final out = <BackupInfo>[];
    for (final id in await _ids(folder)) {
      try {
        out.add(_info(id, await _readMeta(folder, id)));
      } catch (e, st) {
        _logger.warning('Skipping an unreadable backup', e, st);
      }
    }
    return out;
  }

  static Future<List<String>> _ids(Directory folder) async {
    final names = [
      await for (final f in folder.list())
        if (f is File) p.basename(f.path),
    ];
    return [
      for (final name in names)
        if (name.endsWith('.json') && !name.endsWith(_meta))
          name.substring(0, name.length - '.json'.length),
    ]..sort((a, b) => b.compareTo(a));
  }

  Future<File> file(String id) async =>
      File(p.join((await _folder()).path, '$id.json'));

  Future<AccountSnapshot> read(String id) async =>
      BackupFormat.read(await (await file(id)).readAsString());

  Future<void> _prune(Directory folder, {String? undoing}) async {
    try {
      for (final id in (await _ids(folder)).skip(keep)) {
        if (id == undoing) continue;
        for (final name in ['$id.json', '$id$_meta']) {
          final old = File(p.join(folder.path, name));
          if (old.existsSync()) await old.delete();
        }
      }
    } on FileSystemException catch (e, st) {
      _logger.warning('Could not remove an old backup', e, st);
    }
  }
}
