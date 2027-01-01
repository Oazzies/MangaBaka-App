import 'package:mangabaka_app/features/library/models/entry_edit.dart';

/// The changes to one series that still have to be sent.
class WaitingEdit {
  final String seriesId;
  final String title;
  final String coverUrl;
  final EntryValues values;

  const WaitingEdit({
    required this.seriesId,
    required this.title,
    required this.coverUrl,
    required this.values,
  });
}

extension WaitingEditCount on List<WaitingEdit> {
  int get changes => fold(0, (sum, edit) => sum + edit.values.length);
}

sealed class EditNotice {
  const EditNotice();
}

/// The first change that could not be sent right away.
class EditSavedOnDevice extends EditNotice {
  const EditSavedOnDevice();
}

/// The server turned down a change that had been waiting, and its old value is back.
class EditRefused extends EditNotice {
  final String title;

  const EditRefused(this.title);
}
