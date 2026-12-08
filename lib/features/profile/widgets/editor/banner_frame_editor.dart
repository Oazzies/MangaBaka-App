import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/features/profile/models/banner_crop.dart';
import 'package:mangabaka_app/features/profile/models/profile_banner.dart';

/// The 4:1 banner box showing [image] through [frame]: drag to move it, pinch or scroll to zoom.
/// Without an image, or with one that cannot be decoded, it is an empty surface.
class BannerFrameEditor extends StatefulWidget {
  /// Decoded at most this wide: enough for the box, never the full upload.
  static const int decodeWidth = 1600;

  final ImageProvider? image;
  final ProfileBannerFrame frame;
  final ValueChanged<ProfileBannerFrame>? onChanged;
  final BorderRadius borderRadius;

  const BannerFrameEditor({
    super.key,
    required this.image,
    required this.frame,
    this.onChanged,
    this.borderRadius = BorderRadius.zero,
  });

  @override
  State<BannerFrameEditor> createState() => _BannerFrameEditorState();
}

class _BannerFrameEditorState extends State<BannerFrameEditor> {
  ImageProvider? _provider;
  ImageStream? _stream;
  late final ImageStreamListener _listener = ImageStreamListener(
    _onImage,
    onError: (_, _) {
      if (mounted) setState(() => _size = null);
    },
  );
  Size? _size;
  ProfileBannerFrame? _gestureStart;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(BannerFrameEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image != widget.image) _resolve();
  }

  void _resolve() {
    final image = widget.image;
    final provider = image == null
        ? null
        : ResizeImage(image, width: BannerFrameEditor.decodeWidth);
    if (provider == _provider) return;
    _stream?.removeListener(_listener);
    _provider = provider;
    _size = null;
    _stream = provider?.resolve(createLocalImageConfiguration(context))
      ?..addListener(_listener);
  }

  void _onImage(ImageInfo info, bool _) {
    final size = Size(
      info.image.width.toDouble(),
      info.image.height.toDouble(),
    );
    info.dispose();
    if (mounted && size != _size) setState(() => _size = size);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    super.dispose();
  }

  void _pan(Offset delta, Size box, {double? scale}) {
    final size = _size;
    final onChanged = widget.onChanged;
    if (size == null || onChanged == null) return;
    var next = BannerCrop.panned(size, widget.frame, delta, box);
    final start = _gestureStart;
    if (scale != null && start != null && scale != 1) {
      next = BannerCrop.clamp(x: next.x, y: next.y, zoom: start.zoom * scale);
    }
    onChanged(next);
  }

  void _scroll(PointerSignalEvent event) {
    final onChanged = widget.onChanged;
    if (event is! PointerScrollEvent || onChanged == null || _size == null) {
      return;
    }
    onChanged(
      BannerCrop.zoomed(widget.frame, math.exp(-event.scrollDelta.dy / 400)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = _provider;
    final size = _size;
    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: AspectRatio(
        aspectRatio: BannerCrop.aspect,
        child: ColoredBox(
          color: context.colors.surfaceRaised,
          child: provider == null || size == null
              ? const SizedBox.expand()
              : DerivedLayoutBuilder<Size>(
                  derive: (constraints) => constraints.biggest,
                  builder: (context, box) => Listener(
                    onPointerSignal: _scroll,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onScaleStart: (_) => _gestureStart = widget.frame,
                      onScaleUpdate: (d) => _pan(
                        d.focalPointDelta,
                        box,
                        scale: d.pointerCount > 1 ? d.scale : null,
                      ),
                      onScaleEnd: (_) => _gestureStart = null,
                      child: MouseRegion(
                        cursor: widget.onChanged == null
                            ? MouseCursor.defer
                            : SystemMouseCursors.grab,
                        child: Stack(
                          children: [
                            Positioned.fromRect(
                              rect: BannerCrop.displayRect(
                                size,
                                widget.frame,
                                box,
                              ),
                              child: Image(
                                image: provider,
                                fit: BoxFit.fill,
                                gaplessPlayback: true,
                                errorBuilder: (_, _, _) =>
                                    const SizedBox.shrink(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
