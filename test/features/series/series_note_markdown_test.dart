import 'dart:io';
import 'dart:math';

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
              key: UniqueKey(),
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

  group('nesting', () {
    const most = SeriesNoteMarkdown.maxNesting;

    /// A quote is a box with only a line beside it; a code block has a background too.
    bool isQuote(Widget widget) => switch (widget) {
      DecoratedBox(decoration: BoxDecoration(color: null)) => true,
      _ => false,
    };

    /// How many list items and quotes the deepest text sits in.
    int levels(WidgetTester tester) {
      final deepest = find
          .descendant(
            of: find.byType(MarkdownBody),
            matching: find.byWidgetPredicate(
              (w) => w is Text || w is SelectableText,
            ),
          )
          .evaluate()
          .map((text) {
            var count = 0;
            text.visitAncestorElements((parent) {
              final widget = parent.widget;
              if (widget is Row || isQuote(widget)) count++;
              return widget is! MarkdownBody;
            });
            return count;
          });
      return deepest.reduce(max);
    }

    String indented(int levels, {String by = '  '}) =>
        [for (var i = 0; i < levels; i++) '${by * i}- a'].join('\n');

    testWidgets('ordinary texts keep their levels', (tester) async {
      final texts = {
        List.filled(40, '**Hi!** I read _a lot_.').join('\n\n'): 0,
        '${' ' * 120}on the right': 0,
        '```\n${'> ' * 30}a\n```': 0,
        'above\n\n${'- ' * 40}\n\nbelow': 0,
        List.filled(60, '> A line of a long quote.').join('\n'): 1,
        '- ${'* ' * 40}': 1,
        '- [ ] a\n  - [x] b\n    1. c': 3,
        '> > > a\n> > b\n> - c': 3,
        indented(6): 6,
        indented(most, by: '    '): most,
        '${'> ' * most}a': most,
      };
      for (final MapEntry(key: text, value: expected) in texts.entries) {
        for (final selectable in [true, false]) {
          await pump(tester, text, selectable: selectable);
          expect(levels(tester), expected, reason: text);
        }
      }
    });

    testWidgets('HTML in a quote stays visible', (tester) async {
      for (final selectable in [true, false]) {
        await pump(tester, '> <div>a</div>', selectable: selectable);
        expect(find.textContaining('<div>a</div>'), findsOneWidget);
      }
    });

    testWidgets('deeper levels become one text', (tester) async {
      const deep = most + 30;
      final texts = {
        'quotes': '${'>' * deep}end',
        'bullets': '${'- ' * deep}end',
        'numbers': '${'1. ' * deep}end',
        'to-dos': '${'- [ ] ' * deep}end',
        'mixed': '${'> 1) ' * deep}end',
        'indented': '${indented(deep)} end',
        'indented with tabs': '${indented(deep, by: '\t')} end',
        'on the next line': '1.\n   [ ] ${'>' * deep}end',
        'footnotes': 'a[^1]\n\n${'[^1]: ' * deep}end',
        'footnotes in a list': '- ${'[^1]: ' * deep}end',
        'adding up over lines': [
          for (var i = 0; i < deep; i++) ...['${'> ' * 9}- a', '    > a'],
          'end',
        ].join('\n'),
      };
      for (final MapEntry(key: name, value: text) in texts.entries) {
        for (final selectable in [true, false]) {
          await pump(tester, text, selectable: selectable);
          expect(tester.takeException(), isNull, reason: name);
          expect(levels(tester), lessThanOrEqualTo(most + 1), reason: name);
          expect(find.textContaining('end'), findsOneWidget, reason: name);
        }
      }
    });

    testWidgets('deeper text keeps its words and lines apart', (tester) async {
      final deep = '> ' * (most + 1);
      final text = [
        '# Title',
        'one **two** `three`\\',
        'four ![cover](https://example.com/a.png)',
        '',
        '- five',
        '  - six',
        '',
        '|seven|eight|',
        '|-|-|',
        '|nine|ten|',
      ].map((line) => '$deep$line').join('\n');
      for (final selectable in [true, false]) {
        await pump(tester, text, selectable: selectable);
        expect(
          find.text(
            'Title\none two three\nfour cover\nfive\nsix\nseven\neight\nnine\nten',
          ),
          findsOneWidget,
        );
      }
    });

    testWidgets('empty levels leave no empty lines', (tester) async {
      await pump(
        tester,
        '${'> ' * (most + 1)}a\n${'> ' * (most + 1)}${'- ' * 300}end',
      );
      expect(find.text('a\nend'), findsOneWidget);
    });

    testWidgets('the longest bio is no problem however deep', (tester) async {
      for (final marker in ['>', '- ', '1. ']) {
        await pump(tester, '${marker * (1990 ~/ marker.length)}end');
        expect(tester.takeException(), isNull, reason: marker);
        expect(find.textContaining('end'), findsOneWidget, reason: marker);
      }
    });
  });
}
