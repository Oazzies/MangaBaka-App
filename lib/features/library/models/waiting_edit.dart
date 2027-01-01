import 'package:mangabaka_app/features/library/models/entry_edit.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

/// The changes to one series that still have to be sent.
class WaitingEdit {
  final Series series;
  final EntryValues values;

  const WaitingEdit({required this.series, required this.values});
}

extension WaitingEditCount on List<WaitingEdit> {
  int get changes => fold(0, (sum, edit) => sum + edit.values.length);
}

sealed class EditNotice {
  const EditNotice();
}

/// The first change that could not be sent right away.
class EditSavedOnDevice extends EditNotice {
  /// False when the session ended, and the change waits for the next sign-in.
  final bool isSignedIn;

  const EditSavedOnDevice({required this.isSignedIn});
}

/// The server turned down changes that had been waiting, and the old values are back.
class EditRefused extends EditNotice {
  final List<Series> series;

  const EditRefused(this.series);
}
