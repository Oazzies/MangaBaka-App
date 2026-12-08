import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/widgets/complete_progress_dialog.dart';

/// False when nothing changed: the prompt was dismissed or the update failed.
Future<bool> changeLibraryState(
  BuildContext context, {
  required LibraryService library,
  required String libraryId,
  required Series series,
  required LibraryEntry? entry,
  required String state,
}) async {
  final totalChapters = int.tryParse(series.totalChapters);
  final totalVolumes = int.tryParse(series.finalVolume);
  bool? completeChapters;
  bool? completeVolumes;

  if (state == 'completed' &&
      SettingsManager().autoCompleteChapterProgress ==
          AutoCompleteProgressMode.prompt) {
    final currentChapter = entry?.progressChapter ?? 0;
    final currentVolume = entry?.progressVolume ?? 0;
    final chaptersCanUpdate =
        totalChapters != null &&
        totalChapters > 0 &&
        currentChapter < totalChapters;
    final volumesCanUpdate =
        totalVolumes != null &&
        totalVolumes > 0 &&
        currentVolume < totalVolumes;

    if (chaptersCanUpdate || volumesCanUpdate) {
      final choice = await showCompleteProgressDialog(
        context,
        currentChapter: currentChapter,
        totalChapters: totalChapters,
        currentVolume: currentVolume,
        totalVolumes: totalVolumes,
      );
      if (choice == null) return false;
      completeChapters = choice.updateChapters;
      completeVolumes = choice.updateVolumes;
    }
  }

  try {
    await library.updateLibraryEntryState(
      libraryId,
      state,
      totalChapters: totalChapters,
      totalVolumes: totalVolumes,
      completeChapters: completeChapters,
      completeVolumes: completeVolumes,
    );
    return true;
  } catch (_) {
    if (context.mounted) {
      AppSnackBar.show(
        context,
        LocalizationService().translate('failed_to_update'),
        isError: true,
      );
    }
    return false;
  }
}
