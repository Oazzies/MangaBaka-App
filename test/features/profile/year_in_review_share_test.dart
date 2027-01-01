import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/features/profile/widgets/year_in_review/year_in_review_share_sheet.dart';

import '../../support/test_app.dart';
import '../../support/year_in_review_fixtures.dart';

class _Never extends ImageProvider<_Never> {
  @override
  Future<_Never> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Never key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(Completer<ImageInfo>().future);
}

void main() {
  late List<(String, Uint8List, Rect?)> handed;
  late bool accepted;
  Object? failure;
  Object? refused;
  final review = YearInReviewFixtures.full(covers: true);

  setUpAll(loadAppFonts);
  setUp(() async {
    await setUpEnvironment(const Environment());
    WidgetUtils.debugImageProvider = (_) =>
        const AssetImage('assets/mangabaka512.png');
    handed = [];
    accepted = true;
    failure = null;
    refused = null;
  });
  tearDown(() {
    WidgetUtils.debugImageProvider = null;
    return tearDownEnvironment();
  });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(412, 860),
    double textScale = 1,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => YearInReviewShareSheet(
                  review: review,
                  shareable: () async {
                    if (failure case final failure?) throw failure;
                    return review.shareable(const {'2', '3', '4', '5', '6'});
                  },
                  username: 'reader',
                  genreLabel: (genre) => genre,
                  saves: false,
                  handOver: (name, png, origin) async {
                    if (refused case final refused?) throw refused;
                    handed.add((name, png, origin));
                    return accepted;
                  },
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
    await settle(tester);
  }

  final sheet = find.byType(YearInReviewShareSheet);

  /// Width and height from the PNG header.
  (int, int) sizeOf(Uint8List png) {
    final data = ByteData.sublistView(png);
    return (data.getUint32(16), data.getUint32(20));
  }

  testWidgets('hands over a full size picture and closes', (tester) async {
    await open(tester);
    expect(find.text('@reader'), findsOneWidget);
    await tester.tap(find.text('SHARE'));
    await settle(tester);
    await settle(tester);
    final (name, png, origin) = handed.single;
    expect(name, 'mangabaka-2026-in-review.png');
    expect(sizeOf(png), (1080, 1920));
    expect(origin!.isEmpty, isFalse);
    expect(sheet, findsNothing);
  });

  testWidgets('stays open when sharing is called off', (tester) async {
    accepted = false;
    await open(tester);
    await tester.tap(find.text('SHARE'));
    await settle(tester);
    await settle(tester);
    expect(handed, hasLength(1));
    expect(sheet, findsOneWidget);
    expect(find.text('SHARE'), findsOneWidget);
  });

  testWidgets('offers nothing to share until it knows what is private', (
    tester,
  ) async {
    failure = NetworkException(message: 'offline');
    await open(tester);
    expect(find.text('SHARE'), findsNothing);
    failure = null;
    await tester.tap(find.text('RETRY'));
    await settle(tester);
    await settle(tester);
    expect(find.text('SHARE'), findsOneWidget);
    expect(handed, isEmpty);
  });

  testWidgets('says so when handing over failed, and can go again', (
    tester,
  ) async {
    refused = Exception('no room');
    await open(tester);
    await tester.tap(find.text('SHARE'));
    await settle(tester);
    await settle(tester);
    expect(
      find.descendant(
        of: sheet,
        matching: find.text('Something went wrong. Please try again.'),
      ),
      findsOneWidget,
    );
    refused = null;
    await tester.tap(find.text('RETRY'));
    await settle(tester);
    await settle(tester);
    await tester.tap(find.text('SHARE'));
    await settle(tester);
    await settle(tester);
    expect(handed, hasLength(1));
  });

  testWidgets('a cover that never arrives shows its title', (tester) async {
    WidgetUtils.debugImageProvider = (_) => _Never();
    bool busy() =>
        tester.widget<MbPrimaryButton>(find.byType(MbPrimaryButton)).busy;
    await open(tester);
    expect(busy(), isTrue);
    await tester.pump(const Duration(seconds: 16));
    await settle(tester);
    expect(busy(), isFalse);
    expect(find.text('Yotsuba&!'), findsOneWidget);
  });

  testWidgets('the text size leaves the picture alone', (tester) async {
    await open(tester, size: const Size(320, 480), textScale: 2);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('SHARE'));
    await settle(tester);
    await settle(tester);
    expect(sizeOf(handed.single.$2), (1080, 1920));
  });
}
