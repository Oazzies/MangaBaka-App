import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/cover_preloader.dart';
import 'package:mangabaka_app/core/widgets/design/mb_cover.dart';

void main() {
  testWidgets('a cover loaded ahead is the one the list then shows', (
    tester,
  ) async {
    const url = 'https://cdn.example/a.jpg';
    await tester.pumpWidget(
      const MaterialApp(
        home: MbCover(url: url, width: 118, memCacheWidth: 300),
      ),
    );
    final image = tester.widget<CachedNetworkImage>(
      find.byType(CachedNetworkImage),
    );
    final shown = ResizeImage.resizeIfNeeded(
      image.memCacheWidth,
      image.memCacheHeight,
      CachedNetworkImageProvider(
        image.imageUrl,
        headers: image.httpHeaders,
        cacheKey: image.cacheKey,
      ),
    );
    final ahead = WidgetUtils.imageProvider(url, memCacheWidth: 300);

    // obtainKey answers synchronously, which Future.wait does not cope with.
    final shownKey = await shown.obtainKey(ImageConfiguration.empty);
    final aheadKey = await ahead.obtainKey(ImageConfiguration.empty);
    expect(aheadKey, shownKey);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('scrolling asks for the covers just past the edge, once each', (
    tester,
  ) async {
    final asked = <String>[];
    WidgetUtils.debugImageProvider = (url) {
      asked.add(url);
      return _BlankImage(url);
    };
    addTearDown(() => WidgetUtils.debugImageProvider = null);

    final urls = [for (var i = 0; i < 60; i++) 'cover$i'];
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          child: SizedBox(
            width: 400,
            height: 100,
            child: CoverPreloader(
              urls: urls,
              itemExtent: 100,
              coverWidth: 86,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemExtent: 100,
                itemCount: urls.length,
                itemBuilder: (_, i) => Text('$i'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(asked, urls.take(4 + CoverPreloader.ahead));

    await tester.drag(find.byType(ListView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(asked.toSet(), hasLength(asked.length));
    expect(asked.length, inInclusiveRange(14, 7 + CoverPreloader.ahead));
  });
}

class _BlankImage extends ImageProvider<_BlankImage> {
  final String url;

  const _BlankImage(this.url);

  @override
  Future<_BlankImage> obtainKey(ImageConfiguration configuration) =>
      Future.value(this);

  @override
  ImageStreamCompleter loadImage(_BlankImage key, ImageDecoderCallback _) =>
      OneFrameImageStreamCompleter(_blank());

  static Future<ImageInfo> _blank() async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder);
    return ImageInfo(image: recorder.endRecording().toImageSync(1, 1));
  }
}
