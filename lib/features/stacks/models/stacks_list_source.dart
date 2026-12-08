import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/network/paged_list.dart';
import 'package:mangabaka_app/features/stacks/models/stack_enums.dart';
import 'package:mangabaka_app/features/stacks/models/stack_summary.dart';
import 'package:mangabaka_app/features/stacks/services/stack_service.dart';

sealed class StacksListSource {
  const StacksListSource();

  const factory StacksListSource.newest() = _Newest;
  const factory StacksListSource.featured() = _Featured;
  const factory StacksListSource.series(String seriesId, String seriesTitle) =
      _ForSeries;
  const factory StacksListSource.user(String username, String name) = _ByUser;
  const factory StacksListSource.mine() = _Mine;
  const factory StacksListSource.saved() = _Saved;
  const factory StacksListSource.followed() = _Followed;
  const factory StacksListSource.search(String query) = _Search;

  String title(LocalizationService l10n);

  String? subtitle(LocalizationService l10n) => null;

  bool get hasSortAndSpoilerFilters => false;

  List<StackSort> get sorts => StackSort.browsable;

  StackSort get defaultSort => StackSort.mostVoted;

  String get emptyKey => 'stacks_empty';

  bool get ownerView => false;

  /// Reloads when [StackStatusController.listsRevision] moves.
  bool get personal => false;

  Future<PagedList<StackSummary>> load(
    StackService service,
    int page, {
    StackSort sort = StackSort.mostVoted,
    StackSpoilerFilter spoilers = StackSpoilerFilter.exclude,
  });
}

class _Newest extends StacksListSource {
  const _Newest();
  @override
  String title(LocalizationService l10n) => l10n.translate('stacks_new');
  @override
  Future<PagedList<StackSummary>> load(
    s,
    page, {
    sort = StackSort.mostVoted,
    spoilers = StackSpoilerFilter.exclude,
  }) => s.browse(page: page);
}

class _Featured extends StacksListSource {
  const _Featured();
  @override
  String title(LocalizationService l10n) => l10n.translate('stacks_featured');
  @override
  Future<PagedList<StackSummary>> load(
    s,
    page, {
    sort = StackSort.mostVoted,
    spoilers = StackSpoilerFilter.exclude,
  }) => s.browse(page: page, featured: true);
}

class _ForSeries extends StacksListSource {
  final String seriesId;
  final String seriesTitle;
  const _ForSeries(this.seriesId, this.seriesTitle);
  @override
  String title(LocalizationService l10n) => l10n.translate('stacks_in_these');
  @override
  String? subtitle(LocalizationService l10n) => seriesTitle;
  @override
  bool get hasSortAndSpoilerFilters => true;
  @override
  Future<PagedList<StackSummary>> load(
    s,
    page, {
    sort = StackSort.mostVoted,
    spoilers = StackSpoilerFilter.exclude,
  }) => s.forSeries(seriesId, page: page, sort: sort, spoilers: spoilers);
}

class _ByUser extends StacksListSource {
  final String username;
  final String name;
  const _ByUser(this.username, this.name);
  @override
  String title(LocalizationService l10n) =>
      l10n.translate('stacks_by_user').replaceAll('{name}', name);
  @override
  Future<PagedList<StackSummary>> load(
    s,
    page, {
    sort = StackSort.mostVoted,
    spoilers = StackSpoilerFilter.exclude,
  }) => s.byUser(username, page: page);
}

class _Mine extends StacksListSource {
  const _Mine();
  @override
  bool get personal => true;
  @override
  String title(LocalizationService l10n) => l10n.translate('stacks_mine');
  @override
  bool get ownerView => true;
  @override
  Future<PagedList<StackSummary>> load(
    s,
    page, {
    sort = StackSort.mostVoted,
    spoilers = StackSpoilerFilter.exclude,
  }) => s.mine(page: page);
}

class _Saved extends StacksListSource {
  const _Saved();
  @override
  bool get personal => true;
  @override
  String title(LocalizationService l10n) => l10n.translate('stacks_saved');
  @override
  Future<PagedList<StackSummary>> load(
    s,
    page, {
    sort = StackSort.mostVoted,
    spoilers = StackSpoilerFilter.exclude,
  }) => s.saved(page: page);
}

class _Followed extends StacksListSource {
  const _Followed();
  @override
  bool get personal => true;
  @override
  String title(LocalizationService l10n) => l10n.translate('stacks_followed');
  @override
  Future<PagedList<StackSummary>> load(
    s,
    page, {
    sort = StackSort.mostVoted,
    spoilers = StackSpoilerFilter.exclude,
  }) => s.followed(page: page);
}

class _Search extends StacksListSource {
  final String query;
  const _Search(this.query);
  @override
  String title(LocalizationService l10n) => query;
  @override
  bool get hasSortAndSpoilerFilters => true;
  @override
  List<StackSort> get sorts => const [
    StackSort.relevance,
    ...StackSort.browsable,
  ];
  @override
  StackSort get defaultSort => StackSort.relevance;
  @override
  String get emptyKey => 'no_results';
  @override
  bool operator ==(Object other) => other is _Search && other.query == query;
  @override
  int get hashCode => Object.hash(_Search, query);
  @override
  Future<PagedList<StackSummary>> load(
    s,
    page, {
    sort = StackSort.mostVoted,
    spoilers = StackSpoilerFilter.exclude,
  }) => s.search(query, page: page, sort: sort, spoilers: spoilers);
}
