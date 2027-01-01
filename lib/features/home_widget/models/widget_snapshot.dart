import 'package:flutter/painting.dart';
import 'package:mangabaka_app/core/theme/palette/mb_palette.dart';

enum WidgetView { rows, empty, signedOut }

/// All the home screen widget shows. Android draws it and keeps the last one, so it also works
/// while the app is closed.
class WidgetSnapshot {
  const WidgetSnapshot({
    required this.view,
    required this.light,
    required this.dark,
    this.account,
    this.rows = const [],
    this.message = '',
    this.button = '',
    this.addLabel = '',
    this.undoLabel = '',
    this.finishLabel = '',
  });

  final WidgetView view;

  /// The same palette twice when the app does not follow the system.
  final MbPalette light;
  final MbPalette dark;

  /// Whose library it is: a tap on it is never sent to another account.
  final String? account;
  final List<WidgetRow> rows;
  final String message;
  final String button;

  /// For screen readers, with a `{title}` in them.
  final String addLabel;
  final String undoLabel;
  final String finishLabel;

  Map<String, Object?> toJson() => {
    'view': view.name,
    'account': account,
    'light': _colors(light),
    'dark': _colors(dark),
    'message': message,
    'button': button,
    'addLabel': addLabel,
    'undoLabel': undoLabel,
    'finishLabel': finishLabel,
    'rows': [for (final row in rows) row.toJson()],
  };

  static Map<String, int> _colors(MbPalette palette) => {
    for (final MapEntry(:key, :value) in <String, Color>{
      'surface': palette.surface,
      'cover': palette.surfaceRaised,
      'outline': palette.border,
      'text': palette.text,
      'muted': palette.textMuted,
      'accent': palette.accent,
      'onAccent': palette.onAccent,
    }.entries)
      key: value.toARGB32(),
  };
}

class WidgetRow {
  const WidgetRow({
    required this.seriesId,
    required this.title,
    required this.coverUrl,
    required this.coverPath,
    required this.isBlurred,
    required this.isVolume,
    required this.value,
    required this.last,
    required this.asksAtLast,
    required this.progress,
  });

  final String seriesId;
  final String title;
  final String coverUrl;

  /// Null until the cover is on the device.
  final String? coverPath;
  final bool isBlurred;
  final bool isVolume;
  final int value;

  /// How far a +1 may go without the app asking something. Null without an end.
  final int? last;

  /// Whether the app asks to mark the series as completed there.
  final bool asksAtLast;

  /// With a `{value}` in it.
  final String progress;

  Map<String, Object?> toJson() => {
    'id': seriesId,
    'title': title,
    'cover': coverPath,
    'isBlurred': isBlurred,
    'isVolume': isVolume,
    'value': value,
    'last': last,
    'asksAtLast': asksAtLast,
    'progress': progress,
  };
}
