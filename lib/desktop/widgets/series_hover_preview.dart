import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/markdown_utils.dart';

part 'series_hover_preview_overlay_part.dart';
part 'series_hover_preview_card_part.dart';

class SeriesHoverPreviewController {
  static final SeriesHoverPreviewController instance =
      SeriesHoverPreviewController._();
  SeriesHoverPreviewController._();

  OverlayEntry? _entry;
  Timer? _dwellTimer;
  BuildContext? _dwellContext;
  String? _activeSeriesId;

  final ValueNotifier<Offset> mousePosition = ValueNotifier<Offset>(
    Offset.zero,
  );

  void onPointerMove(Offset globalPos) {
    mousePosition.value = globalPos;
  }

  void show({
    required BuildContext context,
    Series? series,
    String? seriesId,
    required Offset initialPos,
    Duration delay = const Duration(milliseconds: 30),
  }) {
    final targetId = series?.id ?? seriesId;
    if (targetId == null) return;

    mousePosition.value = initialPos;

    if (_activeSeriesId == targetId && _entry != null) {
      return;
    }

    _dwellTimer?.cancel();
    _dwellContext = context;
    _dwellTimer = Timer(delay, () {
      _dwellTimer = null;
      _dwellContext = null;
      if (!context.mounted) return;
      _display(context: context, series: series, seriesId: targetId);
    });
  }

  /// A hover source leaving the tree takes its pending or shown preview with it.
  void release(BuildContext context, String? seriesId) {
    if (identical(_dwellContext, context) ||
        (seriesId != null && _activeSeriesId == seriesId)) {
      hide();
    }
  }

  void hide() {
    _dwellTimer?.cancel();
    _dwellTimer = null;
    _dwellContext = null;
    _entry?.remove();
    _entry = null;
    _activeSeriesId = null;
  }

  void _display({
    required BuildContext context,
    Series? series,
    required String seriesId,
  }) {
    _entry?.remove();
    _entry = null;
    _activeSeriesId = seriesId;

    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    final seriesService = getIt<SeriesService>();
    _entry = OverlayEntry(
      builder: (ctx) => _SeriesPreviewOverlay(
        initialSeries: series,
        seriesId: seriesId,
        seriesService: seriesService,
      ),
    );

    overlay.insert(_entry!);
  }
}

class SeriesHoverPreview extends StatefulWidget {
  final Widget child;
  final Series? series;
  final String? seriesId;
  final bool enabled;

  const SeriesHoverPreview({
    super.key,
    required this.child,
    this.series,
    this.seriesId,
    this.enabled = true,
  });

  @override
  State<SeriesHoverPreview> createState() => _SeriesHoverPreviewState();
}

class _SeriesHoverPreviewState extends State<SeriesHoverPreview> {
  @override
  void dispose() {
    SeriesHoverPreviewController.instance.release(
      context,
      widget.series?.id ?? widget.seriesId,
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || !DesktopLayout.isDesktopPlatform) {
      return widget.child;
    }

    return Listener(
      onPointerDown: (_) => SeriesHoverPreviewController.instance.hide(),
      child: MouseRegion(
        onEnter: (event) {
          SeriesHoverPreviewController.instance.show(
            context: context,
            series: widget.series,
            seriesId: widget.seriesId,
            initialPos: event.position,
          );
        },
        onHover: (event) {
          SeriesHoverPreviewController.instance.onPointerMove(event.position);
        },
        onExit: (_) {
          SeriesHoverPreviewController.instance.hide();
        },
        child: widget.child,
      ),
    );
  }
}
