part of 'desktop_filter_panel.dart';

class _LanguageChips extends StatefulWidget {
  final List<String> include;
  final List<String> exclude;
  final void Function(List<String> include, List<String> exclude) onChanged;

  const _LanguageChips({
    required this.include,
    required this.exclude,
    required this.onChanged,
  });

  @override
  State<_LanguageChips> createState() => _LanguageChipsState();
}

class _LanguageChipsState extends State<_LanguageChips>
    with AutomaticKeepAliveClientMixin {
  bool _showAll = false;

  /// Like the genres: a cleared chip stays under the pointer until the list is re-collapsed.
  final Set<String> _pinned = {};

  /// The panel's list drops what scrolls out of view, and an opened list would collapse with it.
  @override
  bool get wantKeepAlive => true;

  bool _isShown(String code) =>
      _showAll ||
      SeriesLanguages.common.contains(code) ||
      _pinned.contains(code) ||
      widget.include.contains(code) ||
      widget.exclude.contains(code);

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = LocalizationService();
    final languages = SeriesLanguages.options(l10n);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final {'value': String code, 'label': String label}
                in languages)
              if (_isShown(code))
                DesktopTriChip(
                  label: label,
                  state: SearchFilterController.stateOf(
                    code,
                    widget.include,
                    widget.exclude,
                  ),
                  onChanged: (next) {
                    final (include, exclude) = SearchFilterController.apply(
                      code,
                      next,
                      widget.include,
                      widget.exclude,
                    );
                    if (!SearchFilterLanguageSection.accepts(
                      context,
                      include,
                      exclude,
                    )) {
                      return;
                    }
                    _pinned.add(code);
                    widget.onChanged(include, exclude);
                  },
                ),
          ],
        ),
        const SizedBox(height: 8),
        _TextAction(
          label: _showAll
              ? l10n.translate('show_less')
              : '${l10n.translate('show_all')} (${languages.length})',
          onTap: () => setState(() {
            _showAll = !_showAll;
            _pinned.clear();
          }),
        ),
      ],
    );
  }
}
