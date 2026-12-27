import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/design/mb_cover.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

/// The series that were just found slide in one by one and drift off to the left. It skips ahead
/// when they are found faster than it can show them.
class CoverStream extends StatefulWidget {
  final List<Series> series;
  final double coverWidth;

  const CoverStream({super.key, required this.series, this.coverWidth = 96});

  static const int _visible = 5;

  @override
  State<CoverStream> createState() => _CoverStreamState();
}

class _CoverStreamState extends State<CoverStream>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final List<Series> _shown = [];
  int _next = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: AppMotion.base)
      ..addStatusListener((status) {
        if (status.isCompleted) _advance();
      });
    _advance();
  }

  @override
  void didUpdateWidget(CoverStream old) {
    super.didUpdateWidget(old);
    if (!_controller.isAnimating) _advance();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _advance() {
    final all = widget.series;
    if (_next >= all.length) return;
    if (all.length - _next > CoverStream._visible) {
      _next = all.length - CoverStream._visible;
    }
    _shown.insert(0, all[_next++]);
    if (_shown.length > CoverStream._visible + 1) _shown.removeLast();
    _controller.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final width = widget.coverWidth;
    return ExcludeSemantics(
      child: SizedBox(
        height: width * 1.5 + 12,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = AppMotion.enter.transform(_controller.value);
            final trail = (_shown.length - 2 + t).clamp(
              0,
              CoverStream._visible - 1,
            );
            // The pile as a whole stays in the middle while it grows.
            final front = trail / (CoverStream._visible - 1);
            return Stack(
              alignment: Alignment.center,
              children: [
                for (var i = _shown.length - 1; i >= 0; i--)
                  _at(i - 1 + t, front, _shown[i], width),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _at(double slot, double front, Series series, double width) {
    final opacity = slot < 0 ? 1 + slot : 1 - slot * (1 / CoverStream._visible);
    return Transform.translate(
      key: ValueKey(series.id),
      offset: Offset((front - slot) * width * 0.42, 0),
      child: Transform.scale(
        scale: 1 - slot * 0.12,
        child: Opacity(
          opacity: opacity.clamp(0.0, 1.0),
          child: MbCover(
            url: series.coverUrl,
            width: width,
            radius: 12,
            memCacheWidth: 240,
            blurred: WidgetUtils.isRatingBlurred(series.contentRating),
          ),
        ),
      ),
    );
  }
}
