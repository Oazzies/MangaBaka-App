import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/features/series/services/series_cover_queue.dart';

/// A work's own cover, else one the queue fetched while the card is on screen.
class DesktopUpcomingCover extends StatefulWidget {
  final String? url;
  final String? seriesId;
  final SeriesCoverQueue covers;
  final bool onScreen;

  const DesktopUpcomingCover({
    super.key,
    required this.url,
    required this.seriesId,
    required this.covers,
    required this.onScreen,
  });

  @override
  State<DesktopUpcomingCover> createState() => _DesktopUpcomingCoverState();
}

class _DesktopUpcomingCoverState extends State<DesktopUpcomingCover> {
  /// The id this card asked the queue for, so it withdraws exactly that one.
  String? _shown;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(covariant DesktopUpcomingCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.covers != widget.covers ||
        oldWidget.seriesId != widget.seriesId ||
        oldWidget.url != widget.url ||
        oldWidget.onScreen != widget.onScreen) {
      _withdraw(oldWidget.covers);
      _sync();
    }
  }

  @override
  void dispose() {
    _withdraw(widget.covers);
    super.dispose();
  }

  void _sync() {
    final own = widget.url;
    final id = widget.seriesId;
    if ((own != null && own.isNotEmpty) || id == null) return;
    if (!widget.onScreen) return;
    widget.covers.show(id);
    _shown = id;
  }

  void _withdraw(SeriesCoverQueue covers) {
    final id = _shown;
    if (id == null) return;
    covers.hide(id);
    _shown = null;
  }

  @override
  Widget build(BuildContext context) {
    final own = widget.url;
    if (own != null && own.isNotEmpty) return _image(context, own);
    final id = widget.seriesId;
    if (id == null) return _placeholder(context);
    return ListenableBuilder(
      listenable: widget.covers,
      builder: (context, _) {
        final fetched = widget.covers.coverFor(id);
        return fetched == null
            ? _placeholder(context)
            : _image(context, fetched);
      },
    );
  }

  Widget _image(BuildContext context, String url) => WidgetUtils.networkImage(
    url: url,
    fit: BoxFit.cover,
    memCacheWidth: WidgetUtils.decodeWidth(context, 48),
  );

  Widget _placeholder(BuildContext context) => ColoredBox(
    color: context.colors.surfaceRaised,
    child: Icon(Icons.book_outlined, size: 20, color: context.colors.textMuted),
  );
}
