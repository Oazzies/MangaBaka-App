import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/home/models/home_section.dart';

export 'package:mangabaka_app/features/home/models/home_section.dart';

/// Which sections Home shows, and in what order.
class HomeLayout {
  /// Every section, the hidden ones in their place.
  final List<HomeSection> order;
  final Set<HomeSection> hidden;

  const HomeLayout._(this.order, this.hidden);

  static const HomeLayout initial = HomeLayout._(HomeSection.values, {});

  /// A section this version added stands after the one that precedes it by default.
  factory HomeLayout.of(
    Iterable<String> storedOrder,
    Iterable<String> storedHidden,
  ) {
    final order = HomeSection.named(storedOrder).toList();
    for (final section in HomeSection.values) {
      if (order.contains(section)) continue;
      final before = section.index == 0
          ? -1
          : order.indexOf(HomeSection.values[section.index - 1]);
      order.insert(before + 1, section);
    }
    return HomeLayout._(order, HomeSection.named(storedHidden));
  }

  factory HomeLayout.stored() {
    final settings = SettingsManager();
    return HomeLayout.of(
      settings.homeSectionOrder,
      settings.hiddenHomeSections,
    );
  }

  Future<void> store() => SettingsManager().setHomeLayout(
    order: isInOrder ? const [] : [for (final s in order) s.name],
    hidden: [for (final s in hidden) s.name],
  );

  Iterable<HomeSection> get visible => order.where(shows);

  bool shows(HomeSection section) => !hidden.contains(section);

  bool get isInitial => hidden.isEmpty && isInOrder;

  bool get isInOrder {
    for (var i = 0; i < order.length; i++) {
      if (order[i].index != i) return false;
    }
    return true;
  }

  HomeLayout toggled(HomeSection section) => HomeLayout._(
    order,
    shows(section) ? {...hidden, section} : ({...hidden}..remove(section)),
  );

  /// Moves within [listed], the sections the user sees; the others keep their place.
  HomeLayout moved(List<HomeSection> listed, int from, int to) {
    final next = [...listed];
    next.insert(to, next.removeAt(from));
    final moving = listed.toSet();
    final refill = next.iterator;
    return HomeLayout._([
      for (final s in order)
        moving.contains(s) ? (refill..moveNext()).current : s,
    ], hidden);
  }
}
