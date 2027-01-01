import 'dart:math';

import 'package:mangabaka_app/features/library/models/entry_edit.dart';

/// What stands when an edit that had to wait meets another change to the same field. The newest
/// wins, except that waiting progress never lowers the website's and no written note is lost.
Object? settleClash(
  EntryEdit field, {
  required Object? own,
  required Object? website,
  required bool isWebsiteNewer,
}) => switch ((field, own, website)) {
  (EntryEdit.note, final String own, final String website) => _bothNotes(
    website,
    own,
  ),
  (EntryEdit.chapter || EntryEdit.volume, final int? own, final int? website)
      when !isWebsiteNewer =>
    _furthest(own, website),
  _ => isWebsiteNewer ? website : own,
};

int? _furthest(int? a, int? b) => a == null || b == null ? a ?? b : max(a, b);

String _bothNotes(String website, String own) {
  if (website.contains(own)) return website;
  if (own.contains(website)) return own;
  return '$website\n\n$own';
}
