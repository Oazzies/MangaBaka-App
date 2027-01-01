import 'dart:math';
import 'dart:typed_data';

import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/services/readers/proto_fields.dart';

/// A series to attach to a manga in the backup.
class MihonLink {
  const MihonLink({
    required this.seriesId,
    required this.title,
    required this.values,
  });

  final int seriesId;
  final String title;
  final EntryValues values;
}

/// The backup of Mihon and its forks. Field numbers are those of its `Backup*.kt` models.
class MihonBackup {
  MihonBackup._(this._data, this._manga);

  final Uint8List _data;
  final List<_Manga> _manga;

  static const int _mangaBaka = 11;

  /// The order the site takes a reading status from when several trackers are attached.
  static const _trackers = [_mangaBaka, 2, 1, 7, 4, 3];

  /// Null for a file that is no Mihon backup.
  static MihonBackup? tryParse(Uint8List data) {
    final List<ProtoField> fields;
    try {
      fields = Proto.read(data);
      final categories = <int, String>{
        for (final f in fields)
          if (f.number == 2 && f.bytes != null) ..._category(f.bytes!),
      };
      final manga = [
        for (final f in fields)
          if (f.number == 1 && f.bytes != null) _Manga(f.bytes!, categories),
      ];
      if (manga.isEmpty || manga.every((m) => m.entry.title.isEmpty)) {
        return null;
      }
      return MihonBackup._(data, manga);
    } on FormatException {
      return null;
    }
  }

  static Map<int, String> _category(Uint8List data) {
    var name = '';
    var order = 0;
    for (final f in Proto.read(data)) {
      if (f.number == 1) name = f.string.trim();
      if (f.number == 2) order = f.varint ?? 0;
    }
    return name.isEmpty ? const {} : {order: name};
  }

  /// Only what is in the Mihon library: a backup also remembers series that were merely opened.
  List<ImportEntry> get entries => [
    for (final m in _manga)
      if (m.isFavorite) m.entry,
  ];

  int get linkedCount => _manga.where((m) => m.isFavorite && m.isLinked).length;

  /// The backup with MangaBaka tracking added where [linkFor] knows the series. Every other byte
  /// comes back as it went in, and a manga that already has the tracking is left alone.
  Uint8List withTracking(MihonLink? Function(ImportEntry entry) linkFor) {
    final out = ProtoWriter();
    final links = <int, MihonLink>{
      for (final (i, m) in _manga.indexed)
        if (m.isFavorite && !m.isLinked) i: ?linkFor(m.entry),
    };
    var index = 0;
    for (final (start, end, isManga) in _spans()) {
      final link = isManga ? links[index] : null;
      if (link == null) {
        out.raw(Uint8List.sublistView(_data, start, end));
      } else {
        final manga = ProtoWriter()
          ..raw(_manga[index].data)
          ..bytes(18, _tracking(link));
        out.bytes(1, manga.take());
      }
      if (isManga) index++;
    }
    return out.take();
  }

  /// Where each top level field starts and ends.
  Iterable<(int, int, bool)> _spans() sync* {
    for (final f in Proto.spans(_data)) {
      yield (f.start, f.end, f.number == 1 && f.isBytes);
    }
  }

  static const _statuses = {
    'reading': 1,
    'completed': 2,
    'paused': 3,
    'dropped': 4,
    'plan_to_read': 5,
    'rereading': 6,
    'considering': 7,
  };

  static Uint8List _tracking(MihonLink link) {
    final values = link.values;
    final out = ProtoWriter()
      ..varint(1, _mangaBaka)
      // Required by Mihon, though its MangaBaka tracker finds the entry by the series id.
      ..varint(2, 0)
      ..string(4, 'https://mangabaka.org/${link.seriesId}')
      ..string(5, link.title);
    if (values.chapter case final n?) out.float(6, n.toDouble());
    if (values.rating case final n?) out.float(8, n.toDouble());
    out.varint(9, _statuses[values.state] ?? 5);
    if (_millis(values.startDate) case final n?) out.varint(10, n);
    if (_millis(values.finishDate) case final n?) out.varint(11, n);
    if (values.isPrivate) out.varint(12, 1);
    out.varint(100, link.seriesId);
    return out.take();
  }

  static int? _millis(String? day) {
    final at = day == null ? null : DateTime.tryParse(day);
    final millis = at?.millisecondsSinceEpoch;
    return millis == null || millis <= 0 ? null : millis;
  }
}

class _Manga {
  _Manga(this.data, Map<int, String> categories) {
    var title = '';
    String? note;
    var readChapter = 0.0;
    final lists = <String>[];
    final tracks = <int, _Track>{};
    for (final f in Proto.read(data)) {
      switch (f.number) {
        case 3:
          title = f.string.trim();
        case 16 when f.bytes != null:
          readChapter = max(readChapter, _readChapter(f.bytes!));
        case 17:
          for (final order in f.varints) {
            if (categories[order] case final name?) lists.add(name);
          }
        case 18 when f.bytes != null:
          final track = _Track(Proto.read(f.bytes!));
          tracks[track.site] = track;
        case 100:
          isFavorite = f.varint != 0;
        case 110:
          note = f.string;
      }
    }
    isLinked = tracks.containsKey(MihonBackup._mangaBaka);

    final main = MihonBackup._trackers
        .map((site) => tracks[site])
        .nonNulls
        .firstOrNull;
    final chapter = max(readChapter, main?.chapter ?? 0);
    entry = ImportEntry(
      title,
      seriesId: tracks[MihonBackup._mangaBaka]?.mediaId,
      ids: {
        for (final track in tracks.values)
          if (track.siteId case (final site, final id)) site: id,
      },
      values: EntryValues({
        EntryField.state: main?.state,
        // A 32 bit 1.1 reads back as 1.10000002.
        EntryField.chapter: (chapter * 100).round() / 100,
        EntryField.rating: main?.rating,
        EntryField.startDate: main?.start,
        EntryField.finishDate: main?.finish,
        EntryField.note: note,
        EntryField.isPrivate: main == null || !main.isPrivate ? null : true,
      }),
      lists: lists,
      ratingStep: main?.ratingStep ?? 1,
    );
  }

  final Uint8List data;

  // Mihon leaves the default out of the file, and it is true.
  bool isFavorite = true;
  late final bool isLinked;
  late final ImportEntry entry;

  static double _readChapter(Uint8List data) {
    var read = false;
    var number = 0.0;
    for (final f in Proto.read(data)) {
      if (f.number == 4) read = f.varint == 1;
      if (f.number == 9) number = f.float;
    }
    return read && number.isFinite ? number : 0;
  }
}

class _Track {
  _Track(List<ProtoField> fields) {
    for (final f in fields) {
      switch (f.number) {
        case 1:
          site = f.varint ?? 0;
        case 3 || 100 when (f.varint ?? 0) > 0:
          mediaId = f.varint;
        case 6:
          chapter = f.float.isFinite ? f.float : 0;
        case 8:
          score = f.float.isFinite ? f.float : 0;
        case 9:
          status = f.varint;
        case 10:
          start = _day(f.varint);
        case 11:
          finish = _day(f.varint);
        case 12:
          isPrivate = f.varint == 1;
      }
    }
  }

  int site = 0;
  int? mediaId;
  double chapter = 0;
  double score = 0;
  int? status;
  String? start;
  String? finish;
  bool isPrivate = false;

  /// Mihon keeps a local midnight. No [DateTime] can be later than 8640000000000000.
  static String? _day(int? millis) {
    if (millis == null || millis <= 0 || millis > 8640000000000000) return null;
    final day = DateTime.fromMillisecondsSinceEpoch(millis);
    return day.toIso8601String().substring(0, 10);
  }

  (TrackerSite, String)? get siteId {
    final id = mediaId;
    if (id == null) return null;
    return switch (site) {
      1 || 4 => (TrackerSite.myAnimeList, '$id'), // Shikimori shares these ids.
      2 => (TrackerSite.aniList, '$id'),
      3 => (TrackerSite.kitsu, '$id'),
      7 => (TrackerSite.mangaUpdates, id.toRadixString(36)),
      _ => null,
    };
  }

  static const _common = {
    1: 'reading',
    2: 'completed',
    3: 'paused',
    4: 'dropped',
    5: 'plan_to_read',
    6: 'rereading',
    7: 'considering',
  };

  String? get state => switch (site) {
    1 =>
      const {6: 'plan_to_read', 7: 'rereading'}[status] ??
          (status == 5 ? null : _common[status]),
    7 => const {
      0: 'reading',
      1: 'plan_to_read',
      2: 'completed',
      3: 'dropped',
      4: 'paused',
    }[status ?? 0],
    _ => _common[status],
  };

  double? get rating => switch (site) {
    2 || MihonBackup._mangaBaka => score,
    // Kitsu scores moved from a 10 to a 20 scale, and a low one doesn't say which it is.
    3 => score > 10 ? score * 5 : null,
    _ => score * 10,
  };

  int get ratingStep => switch (site) {
    1 || 4 => 10,
    3 => 5,
    _ => 1,
  };
}
