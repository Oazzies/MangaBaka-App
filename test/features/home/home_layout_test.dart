import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/home/models/home_layout.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const all = HomeSection.values;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
  });

  test('without anything stored every section shows in its own order', () {
    expect(HomeLayout.stored().visible, all);
    expect(HomeLayout.stored().isInitial, isTrue);
  });

  test('a section this version added stands where it would by default', () {
    final stored = [
      for (final s in all.reversed)
        if (s != HomeSection.news && s != HomeSection.trending) s.name,
    ];
    final order = HomeLayout.of([...stored, 'gone'], const ['gone']).order;
    expect(order, hasLength(all.length));
    expect(order.first, HomeSection.trending);
    expect(
      order.indexOf(HomeSection.news),
      order.indexOf(HomeSection.followedStacks) + 1,
    );
  });

  test('moving within the listed sections leaves the others in place', () {
    const initial = HomeLayout.initial;
    final listed = [
      for (final s in initial.order)
        if (!s.needsAccount) s,
    ];
    final moved = initial.moved(listed, 0, listed.length - 1);
    expect(moved.order.first, HomeSection.upcoming);
    expect(moved.order.last, HomeSection.trending);
    for (final s in all.where((s) => s.needsAccount)) {
      expect(moved.order.indexOf(s), s.index, reason: s.name);
    }
  });

  test('order and hidden sections survive a restart', () async {
    final layout = HomeLayout.initial
        .moved(all, 0, 3)
        .toggled(HomeSection.publishers);
    await layout.store();
    SettingsManager.resetForTesting();
    await SettingsManager().init();

    final stored = HomeLayout.stored();
    expect(stored.order, layout.order);
    expect(stored.shows(HomeSection.publishers), isFalse);
    expect(stored.isInitial, isFalse);

    await HomeLayout.initial.store();
    expect(HomeLayout.stored().isInitial, isTrue);
    expect(SettingsManager().homeSectionOrder, isEmpty);
  });
}
