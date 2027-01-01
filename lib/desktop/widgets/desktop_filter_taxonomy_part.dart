part of 'desktop_filter_panel.dart';

extension _DesktopFilterTaxonomy on _DesktopFilterPanelState {
  Widget _genreSection(LocalizationService l10n) {
    if (_vocab.isLoadingMetadata) return _loadingLine();
    final genres = _vocab.genres;

    final visible = _showAllGenres
        ? genres
        : [
            for (final (i, g) in genres.indexed)
              if (i < _DesktopFilterPanelState._collapsedGenreCount ||
                  _isGenreKept(g['value']?.toString() ?? ''))
                g,
          ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _chipWrap([
          for (final g in visible)
            _chip(
              label: g['label']?.toString() ?? '',
              state: _stateOf(
                g['value']?.toString() ?? '',
                _f.genre,
                _f.genreNot,
              ),
              onChanged: (s) {
                final value = g['value']?.toString() ?? '';
                _pinnedGenres.add(value);
                final (inc, exc) = _apply(value, s, _f.genre, _f.genreNot);
                _emit(_f.copyWith(genre: inc, genreNot: exc));
              },
            ),
        ]),
        if (genres.length > _DesktopFilterPanelState._collapsedGenreCount) ...[
          const SizedBox(height: 8),
          DesktopTextAction(
            label: _showAllGenres
                ? l10n.translate('show_less')
                : '${l10n.translate('show_all')} (${genres.length})',
            onTap: () => _updateState(() {
              _showAllGenres = !_showAllGenres;
              _pinnedGenres.clear();
            }),
          ),
        ],
      ],
    );
  }

  bool _isGenreKept(String value) =>
      _pinnedGenres.contains(value) ||
      _f.genre.contains(value) ||
      _f.genreNot.contains(value);

  String _tagValue(Map<String, dynamic> tag) => widget.tagsByName
      ? tag['name']?.toString() ?? ''
      : tag['id']?.toString() ?? '';

  String _tagLabel(String value) {
    if (widget.tagsByName) return value;
    final id = int.tryParse(value);
    return id == null ? value : widget.metadata.getTagName(id);
  }

  Widget _tagSection(LocalizationService l10n) {
    final selected = [
      for (final v in _f.tag) (v, TriState.include),
      for (final v in _f.tagNot) (v, TriState.exclude),
    ];

    final preparedQuery = SearchUtils.prepare(_tagQuery);
    final matches = preparedQuery.isEmpty
        ? const <Map<String, dynamic>>[]
        : _vocab.tags
              .where((t) => preparedQuery.matches(t['name']?.toString() ?? ''))
              .take(_DesktopFilterPanelState._maxTagMatches)
              .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DesktopSegmented<String>(
          value: _f.tagMode,
          segments: [
            ('and', l10n.translate('match_all'), null),
            ('or', l10n.translate('match_any'), null),
          ],
          onChanged: (v) => _emit(_f.copyWith(tagMode: v)),
        ),
        const SizedBox(height: 10),
        _SearchBox(
          controller: _tagSearch,
          hint: l10n.translate('search_tags'),
          onChanged: (v) => _updateState(() => _tagQuery = v),
        ),
        if (!preparedQuery.isEmpty) ...[
          const SizedBox(height: 6),
          if (matches.isEmpty)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                l10n.translate('no_results'),
                style: AppTypography.sans(
                  color: context.colors.textMuted,
                  fontSize: 13,
                ),
              ),
            ),
          for (final tag in matches)
            _TagRow(
              name: tag['name']?.toString() ?? '',
              path: tag['name_path']?.toString(),
              state: _stateOf(_tagValue(tag), _f.tag, _f.tagNot),
              onChanged: (s) {
                final (inc, exc) = _apply(_tagValue(tag), s, _f.tag, _f.tagNot);
                _emit(_f.copyWith(tag: inc, tagNot: exc));
              },
            ),
        ],
        if (selected.isNotEmpty) ...[
          const SizedBox(height: 10),
          _chipWrap([
            for (final (value, state) in selected)
              _chip(
                label: _tagLabel(value),
                state: state,
                onChanged: (s) {
                  final (inc, exc) = _apply(value, s, _f.tag, _f.tagNot);
                  _emit(_f.copyWith(tag: inc, tagNot: exc));
                },
              ),
          ]),
        ],
      ],
    );
  }
}
