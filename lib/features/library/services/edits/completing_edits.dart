import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/library/models/entry_edit.dart';

/// A new status, with the progress that goes along when it completes the series.
EntryValues stateEdit(
  LibraryEntryWithSeries? held,
  String state, {
  int? totalChapters,
  int? totalVolumes,
  bool? completeChapters,
  bool? completeVolumes,
}) {
  if (state != 'completed') return {EntryEdit.state: state};
  final isAlways =
      SettingsManager().autoCompleteChapterProgress ==
      AutoCompleteProgressMode.always;
  final chapters = totalChapters ?? _total(held?.series.totalChapters);
  final volumes = totalVolumes ?? _total(held?.series.finalVolume);
  return {
    EntryEdit.state: state,
    if ((completeChapters ?? isAlways) &&
        _isBelow(held?.libraryEntry.progressChapter, chapters))
      EntryEdit.chapter: chapters,
    if ((completeVolumes ?? isAlways) &&
        _isBelow(held?.libraryEntry.progressVolume, volumes))
      EntryEdit.volume: volumes,
  };
}

/// New progress, with what goes along when it reaches the end of a finished series.
EntryValues progressEdit(
  LibraryEntryWithSeries? held, {
  int? chapter,
  int? volume,
}) {
  final asked = {
    if (chapter != null) EntryEdit.chapter: chapter < 0 ? 0 : chapter,
    if (volume != null) EntryEdit.volume: volume < 0 ? 0 : volume,
  };
  final isCompleting =
      SettingsManager().autoCompleteSeriesStatus ==
          AutoCompleteProgressMode.always &&
      held != null &&
      held.series.status?.toLowerCase() == 'completed' &&
      held.libraryEntry.state != 'completed';
  if (!isCompleting) return asked;

  final chapters = _total(held.series.totalChapters);
  final volumes = _total(held.series.finalVolume);
  final isChaptersLeft = _isBelow(held.libraryEntry.progressChapter, chapters);
  final isVolumesLeft = _isBelow(held.libraryEntry.progressVolume, volumes);
  final isAtTheEnd =
      (isChaptersLeft && (asked[EntryEdit.chapter] ?? 0) >= chapters!) ||
      (isVolumesLeft && (asked[EntryEdit.volume] ?? 0) >= volumes!);
  if (!isAtTheEnd) return asked;
  return {
    EntryEdit.state: 'completed',
    if (isChaptersLeft) EntryEdit.chapter: chapters,
    if (isVolumesLeft) EntryEdit.volume: volumes,
    ...asked,
  };
}

int? _total(String? raw) => int.tryParse(raw ?? '');

bool _isBelow(int? progress, int? total) =>
    total != null && total > 0 && (progress ?? 0) < total;
