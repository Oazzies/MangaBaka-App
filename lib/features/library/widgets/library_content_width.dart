import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';

/// How wide the entries are drawn, so what stands above or below them can share their edges.
abstract final class LibraryContentWidth {
  static const double margin = 12;
  static const double spacing = 10;
  static const double _maxList = 800;
  static const double _maxCell = 160;

  /// What an entry leaves empty inside its own box: right of its progress bar, and around a cover.
  static const double _rowEnd = 12;
  static const double _coverMargin = 4;

  static double forGrid(int columns) =>
      columns * _maxCell + (columns - 1) * spacing + 2 * margin;

  /// From the edge of [max] to what is visibly the edge of the entries.
  static EdgeInsets insets(SettingsManager settings) =>
      switch (settings.resolvedLibraryListStyle) {
        AppListStyle.coverOnlyGrid => const EdgeInsets.symmetric(
          horizontal: margin + _coverMargin,
        ),
        AppListStyle.compactGrid => const EdgeInsets.symmetric(
          horizontal: margin,
        ),
        AppListStyle.comfortable ||
        AppListStyle.compact ||
        AppListStyle.minimalList => const EdgeInsets.only(
          left: margin,
          right: margin + _rowEnd,
        ),
      };

  /// The visible edges of the entries, from a box of [width] wide. The app bar stays out of
  /// [safeArea] and the entries don't, so what stands in it has to say how much it lost.
  static EdgeInsets edges(
    double width, {
    EdgeInsets safeArea = EdgeInsets.zero,
  }) {
    final settings = SettingsManager();
    final full = width + safeArea.horizontal;
    final beside = math.max(0.0, full - max(settings)) / 2;
    final insets = LibraryContentWidth.insets(settings);
    return EdgeInsets.only(
      left: math.max(0.0, beside + insets.left - safeArea.left),
      right: math.max(0.0, beside + insets.right - safeArea.right),
    );
  }

  /// Lists only stop growing: grids use the extra width for more columns.
  static double max(SettingsManager settings) {
    if (!settings.resolvedLibraryListStyle.isGrid) return _maxList;
    final columns = settings.resolvedLibraryGridColumnCount;
    return columns > 0 ? forGrid(columns) : double.infinity;
  }
}
