import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';

/// Loads the covers a horizontal list is about to scroll to, so they are there when it arrives.
class CoverPreloader extends StatefulWidget {
  /// One per item in scroll order; an empty url is skipped.
  final List<String> urls;

  /// Cover width plus the gap after it.
  final double itemExtent;

  /// How many of [urls] sit in one step of [itemExtent], as in a two-row grid.
  final int perStep;

  /// The logical width the covers decode for: another than they show with would decode them twice.
  final double coverWidth;

  final Widget child;

  const CoverPreloader({
    super.key,
    required this.urls,
    required this.itemExtent,
    required this.coverWidth,
    required this.child,
    this.perStep = 1,
  });

  /// How many columns past the visible ones are kept ready.
  static const int ahead = 8;

  @override
  State<CoverPreloader> createState() => _CoverPreloaderState();
}

class _CoverPreloaderState extends State<CoverPreloader> {
  final Set<String> _asked = {};

  bool _onMetrics(ScrollMetrics metrics) {
    if (metrics.axis != Axis.horizontal || !metrics.hasContentDimensions) {
      return false;
    }
    final end = metrics.pixels + metrics.viewportDimension;
    final columns = (end / widget.itemExtent).ceil() + CoverPreloader.ahead;
    final wanted = [
      for (final url in widget.urls.take(columns * widget.perStep))
        if (url.isNotEmpty && _asked.add(url)) url,
    ];
    if (wanted.isNotEmpty) _PreloadQueue.shared.add(this, wanted);
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) => _onMetrics(n.metrics),
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: (n) => _onMetrics(n.metrics),
          child: widget.child,
        ),
      );
}

typedef _Job = ({_CoverPreloaderState owner, String url});

/// A few downloads at a time across the app, so preloading never crowds out what is on screen.
class _PreloadQueue {
  static final _PreloadQueue shared = _PreloadQueue();
  static const int _parallel = 4;

  final Queue<_Job> _pending = Queue();
  int _running = 0;

  /// The list touched last goes first: it is the one being looked at.
  void add(_CoverPreloaderState owner, List<String> urls) {
    for (final url in urls.reversed) {
      _pending.addFirst((owner: owner, url: url));
    }
    _pump();
  }

  void _pump() {
    while (_running < _parallel && _pending.isNotEmpty) {
      final (:owner, :url) = _pending.removeFirst();
      if (!owner.mounted) continue;
      _running++;
      precacheImage(
        WidgetUtils.imageProvider(
          url,
          memCacheWidth: WidgetUtils.decodeWidth(
            owner.context,
            owner.widget.coverWidth,
          ),
        ),
        owner.context,
        // The visible cover tries again and reports its own failure.
        onError: (_, _) {},
      ).whenComplete(() {
        _running--;
        _pump();
      });
    }
  }
}
