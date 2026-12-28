part of 'browse_controller.dart';

/// A paste lands in one change; typing waits for a pause instead of looking up each prefix.
bool _scheduleSourceLookupImpl(
  BrowseController self,
  String previous,
  String text,
) {
  self._sourceLinkTimer?.cancel();
  if (self.only != null || SourceLinkParser.parse(text) == null) return false;
  if (text.length - previous.length > 1) {
    self.searchSeries();
  } else {
    self._sourceLinkTimer = Timer(
      BrowseController.sourceLinkDebounce,
      self.searchSeries,
    );
  }
  return true;
}

void _updateSearchQueryImpl(BrowseController self, String text) {
  final previous = self._currentSearchQuery;
  self._currentSearchQuery = text;
  if (_scheduleSourceLookupImpl(self, previous, text)) return;
  if (text.isNotEmpty) return;
  if (self._currentFilters.toMap().isEmpty) {
    self._currentType == BrowseType.publishers
        ? self.searchSeries()
        : self.resetSearchState();
  } else if (self._activeQuery.trim().isNotEmpty) {
    // The relevance-ranked results would otherwise stay under the restored sort.
    self.searchSeries();
  }
}

Future<void> _lookupSourceImpl(BrowseController self, SourceLink link) async {
  BrowseController._logger.info('Resolving pasted $link');
  final generation = ++self._requestGeneration;
  self._activeQuery = self._currentSearchQuery;
  self._currentType = BrowseType.series;
  self._isLoading = true;
  self._isLoadingMore = false;
  self._loadMoreFailed = false;
  self._error = null;
  self._results.restart();
  self._notify();

  try {
    final series = await self._sourceLookup.resolve(link);
    if (_isStaleImpl(self, generation, 'source link')) return;
    self._results.addSeries(
      BrowsePage(items: [series], total: 1, hasMore: false),
    );
    _jumpToTopImpl(self);
    _finishPageImpl(self);
  } catch (e, st) {
    if (generation != self._requestGeneration) return;
    if (e is SourceLookupException) {
      BrowseController._logger.info('Pasted $link did not resolve: $e');
    } else {
      BrowseController._logger.warning('Resolving $link failed', e, st);
    }
    self._isLoading = false;
    self._results.clear();
    self._error = e is SourceLookupException
        ? LocalizationService().translate(e.failure.messageKey)
        : ErrorMessages.describe(e);
    self._errorRetryable = e is! SourceLookupException;
    self._notify();
  }
}

Future<Series?> _submitSearchImpl(BrowseController self) async {
  final link = SourceLinkParser.parse(self._currentSearchQuery);
  await self.searchSeries();
  if (link == null || self._error != null) return null;
  if (SourceLinkParser.parse(self._activeQuery) != link) return null;
  return self._results.series.firstOrNull;
}
