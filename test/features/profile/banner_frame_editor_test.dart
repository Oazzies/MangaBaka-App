import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/features/profile/models/banner_crop.dart';
import 'package:mangabaka_app/features/profile/models/profile_banner.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/banner_frame_editor.dart';

Future<MemoryImage> _square() async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(
    const Rect.fromLTWH(0, 0, 400, 400),
    Paint()..color = const ui.Color(0xFF336699),
  );
  final image = await recorder.endRecording().toImage(400, 400);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return MemoryImage(png!.buffer.asUint8List());
}

void main() {
  late ProfileBannerFrame frame;

  Future<void> pump(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 400);
    addTearDown(tester.view.reset);
    final image = (await tester.runAsync(_square))!;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: Align(
          alignment: Alignment.topCenter,
          child: StatefulBuilder(
            builder: (context, setState) => BannerFrameEditor(
              image: image,
              frame: frame,
              onChanged: (f) => setState(() => frame = f),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 20 && find.byType(Image).evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    expect(find.byType(Image), findsOneWidget);
  }

  setUp(() => frame = ProfileBannerFrame.centered);

  testWidgets('dragging down shows more of the top of the image', (
    tester,
  ) async {
    await pump(tester);
    await tester.drag(find.byType(BannerFrameEditor), const Offset(60, 40));
    await tester.pump();
    expect(frame.x, 50, reason: 'the whole width is already in view');
    expect(frame.y, lessThan(50));
    expect(frame.zoom, 100);
  });

  testWidgets('scrolling zooms, and never past the limits', (tester) async {
    await pump(tester);
    final center = tester.getCenter(find.byType(BannerFrameEditor));
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(center));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, -200)));
    await tester.pump();
    expect(frame.zoom, greaterThan(100));

    for (var i = 0; i < 20; i++) {
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, -400)));
      await tester.pump();
    }
    expect(frame.zoom, BannerCrop.zoomMax);

    for (var i = 0; i < 40; i++) {
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, 400)));
      await tester.pump();
    }
    expect(frame.zoom, BannerCrop.zoomMin);
  });

  testWidgets('a slow drag of many small steps still moves the frame', (
    tester,
  ) async {
    await pump(tester);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(BannerFrameEditor)),
    );
    for (var i = 0; i < 60; i++) {
      await gesture.moveBy(const Offset(0, 1));
      await tester.pump();
    }
    await gesture.up();
    await tester.pump();
    expect(frame.y, lessThan(45));
  });

  testWidgets('small trackpad zoom steps add up', (tester) async {
    await pump(tester);
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(
      mouse.hover(tester.getCenter(find.byType(BannerFrameEditor))),
    );
    for (var i = 0; i < 40; i++) {
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, -1)));
      await tester.pump();
    }
    expect(frame.zoom, greaterThan(105));
  });
}
