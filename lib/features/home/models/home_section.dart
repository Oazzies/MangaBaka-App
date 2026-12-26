/// Home's sections, in the order they stand in until the user picks their own.
/// The names are stored, so renaming one forgets where the user put it.
enum HomeSection {
  trending('trending'),
  upcoming('upcoming_releases'),
  yourWeek('home_your_week', needsAccount: true, comesAndGoes: true),
  forYou('for_you', needsAccount: true),
  becauseYouRead(
    'home_because_you_read',
    needsAccount: true,
    comesAndGoes: true,
  ),
  topGenres('home_top_genres', needsAccount: true),
  publishers('popular_publishers'),
  stacks('stacks'),
  followedStacks(
    'home_followed_stacks',
    needsAccount: true,
    comesAndGoes: true,
  ),
  news('home_latest_news'),
  rising('rising'),
  hiddenGems('hidden_gems'),
  newReleases('new_releases');

  final String labelKey;
  final bool needsAccount;

  /// Empty for many users and on many days, so its place is held only when it was filled last time.
  final bool comesAndGoes;

  const HomeSection(
    this.labelKey, {
    this.needsAccount = false,
    this.comesAndGoes = false,
  });

  static Set<HomeSection> named(Iterable<String> names) => {
    for (final name in names) ?values.asNameMap()[name],
  };
}
