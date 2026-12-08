import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/utils/link_chip.dart';
import 'package:mangabaka_app/features/series/models/series_link.dart';
import 'package:mangabaka_app/features/series/widgets/series_link_list.dart';

SeriesLink _link(String url, {String name = 'AniList', String? language}) =>
    SeriesLink(
      id: '1',
      url: url,
      name: name,
      nameDisplay: name,
      type: 'tracker',
      language: language,
    );

void main() {
  testWidgets('series links become chips without core knowing the type', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SeriesLinkList(
            links: [
              _link('https://anilist.co/manga/1', language: 'en'),
              _link('javascript:alert(1)', name: 'Bad'),
            ],
          ),
        ),
      ),
    );

    final chips = tester
        .widgetList<HoverableLinkChip>(find.byType(HoverableLinkChip))
        .toList();
    expect(chips, hasLength(1));
    expect(chips.single.displayName, 'AniList');
    expect(chips.single.language, 'EN');
    expect(chips.single.uri.host, 'anilist.co');
  });
}
