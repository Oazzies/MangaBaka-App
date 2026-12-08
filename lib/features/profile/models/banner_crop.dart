import 'dart:math' as math;
import 'dart:ui';

import 'package:mangabaka_app/features/profile/models/profile_banner.dart';

/// How a [ProfileBannerFrame] crops an image, the way the server's `cropped_url` does: the box is
/// 4:1, zoom 100 covers it, and x/y place the image like CSS `object-position`.
abstract final class BannerCrop {
  static const double aspect = 4;
  static const int zoomMin = 10;
  static const int zoomMax = 300;

  static ProfileBannerFrame clamp({
    required num x,
    required num y,
    required num zoom,
  }) => ProfileBannerFrame(
    x: x.round().clamp(0, 100),
    y: y.round().clamp(0, 100),
    zoom: zoom.round().clamp(zoomMin, zoomMax),
  );

  /// The part of the image the box shows, as fractions of its width and height.
  static Rect of(Size image, ProfileBannerFrame frame) {
    if (image.isEmpty) return const Rect.fromLTWH(0, 0, 1, 1);
    final z = frame.zoom / 100;
    final cover = math.max(aspect / image.width, 1 / image.height);
    final w = math.min(1.0, aspect / (image.width * cover * z));
    final h = math.min(1.0, 1 / (image.height * cover * z));
    return Rect.fromLTWH(
      (1 - w) * frame.x / 100,
      (1 - h) * frame.y / 100,
      w,
      h,
    );
  }

  /// Where the whole image is drawn in [box] so the crop covers the box, centred.
  static Rect displayRect(Size image, ProfileBannerFrame frame, Size box) {
    if (image.isEmpty || box.isEmpty) return Offset.zero & box;
    final crop = _pixels(of(image, frame), image);
    final k = math.max(box.width / crop.width, box.height / crop.height);
    return Rect.fromLTWH(
      box.width / 2 - crop.center.dx * k,
      box.height / 2 - crop.center.dy * k,
      image.width * k,
      image.height * k,
    );
  }

  /// [delta] is how far the pointer moved over [box]; the image follows it.
  static ProfileBannerFrame panned(
    Size image,
    ProfileBannerFrame frame,
    Offset delta,
    Size box,
  ) {
    if (image.isEmpty || box.isEmpty) return frame;
    final crop = of(image, frame);
    final k = displayRect(image, frame, box).width / image.width;
    double step(double moved, double extent, double visible) =>
        visible >= 1 ? 0 : -moved / (k * extent) / (1 - visible) * 100;
    return clamp(
      x: frame.x + step(delta.dx, image.width, crop.width),
      y: frame.y + step(delta.dy, image.height, crop.height),
      zoom: frame.zoom,
    );
  }

  static ProfileBannerFrame zoomed(ProfileBannerFrame frame, double factor) =>
      clamp(x: frame.x, y: frame.y, zoom: frame.zoom * factor);

  static Rect _pixels(Rect crop, Size image) => Rect.fromLTWH(
    crop.left * image.width,
    crop.top * image.height,
    crop.width * image.width,
    crop.height * image.height,
  );
}
