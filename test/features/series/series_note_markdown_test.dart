import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/series/widgets/series_note_markdown.dart';

import '../../support/fake_backend.dart';

void main() {
  setUp(() => HttpOverrides.global = FakeBackend());
  tearDown(() => HttpOverrides.global = null);

  Future<void> pump(
    WidgetTester tester,
    String data, {
    bool selectable = true,
    MarkdownImageBuilder? imageBuilder,
  }) {
    // What a phone leaves of 360 between the margins.
    tester.view.physicalSize = const Size(328, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SeriesNoteMarkdown(
              data: data,
              selectable: selectable,
              imageBuilder: imageBuilder,
            ),
          ),
        ),
      ),
    );
  }

  List<ImageProvider> images(WidgetTester tester) => [
    for (final image in tester.widgetList<Image>(find.byType(Image)))
      image.image,
  ];

  group('images', () {
    testWidgets('a web image loads', (tester) async {
      await pump(
        tester,
        '![a](https://example.com/a.png) ![b](http://example.com/b.png)',
      );

      expect(images(tester), const [
        NetworkImage('https://example.com/a.png'),
        NetworkImage('http://example.com/b.png'),
      ]);
    });

    testWidgets('any other address shows its alt text', (tester) async {
      await pump(
        tester,
        '![on disk](file:///pictures/a.png) ![no scheme](//example.com/b.png) '
        '![a name](cover.png) ![bundled](resource:assets/images/logo.png) '
        '![inline](data:image/png;base64,AAAA) ![](none.png)',
      );

      expect(find.byType(Image), findsNothing);
      for (final alt in [
        'on disk',
        'no scheme',
        'a name',
        'bundled',
        'inline',
      ]) {
        expect(find.text(alt), findsOneWidget, reason: alt);
      }
    });

    testWidgets('a given builder draws them instead', (tester) async {
      await pump(
        tester,
        '![a](https://example.com/a.png)',
        imageBuilder: (uri, title, alt) => Text('built $alt'),
      );

      expect(find.text('built a'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    });
  });
}
