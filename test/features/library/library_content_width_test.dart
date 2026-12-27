import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/library/widgets/library_content_width.dart';

import '../../support/test_app.dart';

void main() {
  setUp(() async {
    await setUpEnvironment(const Environment());
    await SettingsManager().setListStyle(AppListStyle.comfortable);
  });
  tearDown(tearDownEnvironment);

  test('a narrow box keeps only the margins of the entries', () {
    expect(
      LibraryContentWidth.edges(400),
      const EdgeInsets.only(left: 12, right: 24),
    );
  });

  test('a wide box centres them', () {
    expect(
      LibraryContentWidth.edges(1000),
      const EdgeInsets.only(left: 112, right: 124),
    );
  });

  test('an app bar beside a cutout gives the same line on the screen', () {
    for (final cutout in [
      const EdgeInsets.only(left: 40),
      const EdgeInsets.only(right: 40),
    ]) {
      final edges = LibraryContentWidth.edges(960, safeArea: cutout);
      expect(edges.left + cutout.left, 112);
      expect(edges.right + cutout.right, 124);
    }
  });

  test('never reaches outside its box', () {
    expect(
      LibraryContentWidth.edges(
        360,
        safeArea: const EdgeInsets.symmetric(horizontal: 40),
      ),
      EdgeInsets.zero,
    );
  });
}
