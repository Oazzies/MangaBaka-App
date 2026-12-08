import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/stacks/controllers/stack_status_controller.dart';
import 'package:mangabaka_app/features/stacks/models/stack_enums.dart';
import 'package:mangabaka_app/features/stacks/models/stack_summary.dart';
import 'package:mangabaka_app/features/stacks/models/stacks_list_source.dart';
import 'package:mangabaka_app/features/stacks/services/stack_exceptions.dart';
import 'package:mangabaka_app/features/stacks/services/stack_service.dart';
import 'package:mangabaka_app/features/stacks/widgets/stacks_grid.dart';
import 'package:mangabaka_app/features/stacks/widgets/stacks_paged_filter_bar.dart';

class StacksPagedView extends StatefulWidget {
  final StacksListSource source;

  final List<Widget> leading;
  final StackService service;
  final StackStatusController status;

  const StacksPagedView({
    super.key,
    required this.source,
    required this.service,
    required this.status,
    this.leading = const [],
  });

  @override
  State<StacksPagedView> createState() => StacksPagedViewState();
}

class StacksPagedViewState extends State<StacksPagedView> {
  static const double _loadAhead = 700;

  final LocalizationService _l10n = LocalizationService();
  final ScrollController _scroll = ScrollController();

  final List<StackSummary> _items = [];
  int _page = 0;
  bool _hasNext = true;
  bool _loading = false;
  bool _replacing = false;
  Object? _error;
  late StackSort _sort = widget.source.defaultSort;
  StackSpoilerFilter _spoilers = StackSpoilerFilter.exclude;

  /// Bumped on every reset so a page from a superseded query is dropped.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_maybeLoadMore);
    if (widget.source.personal) _revision.addListener(reload);
    _loadMore();
  }

  /// Held from initState: the controller may be swapped before dispose runs.
  late final ValueNotifier<int> _revision = widget.status.listsRevision;

  @override
  void didUpdateWidget(covariant StacksPagedView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.source.personal != widget.source.personal) {
      widget.source.personal
          ? _revision.addListener(reload)
          : _revision.removeListener(reload);
    }
    if (oldWidget.source == widget.source) return;
    if (!widget.source.sorts.contains(_sort)) {
      _sort = widget.source.defaultSort;
    }
    reload();
  }

  @override
  void dispose() {
    if (widget.source.personal) _revision.removeListener(reload);
    _scroll.dispose();
    super.dispose();
  }

  void reload() {
    if (!mounted) return;
    setState(() {
      _generation++;
      _page = 0;
      _hasNext = true;
      _loading = false;
      _replacing = true;
      _error = null;
    });
    _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasNext) return;
    final generation = _generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await widget.source.load(
        widget.service,
        _page + 1,
        sort: _sort,
        spoilers: _spoilers,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _endReplace();
        final seen = _items.map((s) => s.id).toSet();
        _page++;
        _items.addAll(page.items.where((s) => seen.add(s.id)));
        _hasNext = page.hasNext;
        _loading = false;
      });
      widget.status.request(page.items.map((s) => s.id));
      WidgetsBinding.instance.addPostFrameCallback((_) => _maybeLoadMore());
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _endReplace();
        _loading = false;
        _error = e;
      });
    }
  }

  void _endReplace() {
    if (_replacing && _scroll.hasClients) _scroll.jumpTo(0);
    if (_replacing) _items.clear();
    _replacing = false;
  }

  void _maybeLoadMore() {
    if (!mounted || !_scroll.hasClients || _error != null) return;
    final p = _scroll.position;
    if (p.maxScrollExtent - p.pixels < _loadAhead) _loadMore();
  }

  Future<void> _refresh() async => reload();

  @override
  Widget build(BuildContext context) {
    final desktop = DesktopLayout.isActive(context);
    final pad = desktop
        ? DesktopTokens.pagePadding
        : AppConstants.horizontalPadding;
    final subtitle = widget.source.subtitle(_l10n);

    final scroll = RefreshIndicator(
      color: context.colors.accent,
      onRefresh: _refresh,
      child: CustomScrollView(
        controller: _scroll,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          ...widget.leading,
          if (!desktop && subtitle != null)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(pad, 4, pad, 8),
              sliver: SliverToBoxAdapter(
                child: Text(
                  subtitle,
                  style: AppTypography.sans(
                    color: context.colors.textMuted,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          if (widget.source.hasSortAndSpoilerFilters)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(pad, 4, pad, 14),
              sliver: SliverToBoxAdapter(
                child: StacksPagedFilterBar(
                  l10n: _l10n,
                  sort: _sort,
                  sorts: widget.source.sorts,
                  spoilers: _spoilers,
                  onSortChanged: (s) {
                    if (s == _sort) return;
                    _sort = s;
                    reload();
                  },
                  onSpoilersChanged: (s) {
                    if (s == _spoilers) return;
                    _spoilers = s;
                    reload();
                  },
                ),
              ),
            ),
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: pad),
            sliver: SliverToBoxAdapter(
              child: SizedBox(
                height: 8,
                child: Center(
                  child: _replacing
                      ? LinearProgressIndicator(
                          minHeight: 2,
                          color: context.colors.accent,
                          backgroundColor: Colors.transparent,
                          borderRadius: BorderRadius.circular(1),
                        )
                      : null,
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(pad, 0, pad, 8),
            sliver: _content(),
          ),
          SliverToBoxAdapter(child: _footer()),
        ],
      ),
    );
    if (!desktop) return scroll;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: DesktopTokens.maxPageWidth),
        child: scroll,
      ),
    );
  }

  Widget _content() {
    final firstLoad = _loading && !_replacing && _items.isEmpty;
    if (_items.isEmpty && !firstLoad && _error == null) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 64),
          child: Column(
            children: [
              Icon(
                Icons.layers_rounded,
                size: 44,
                color: context.colors.textMuted,
              ),
              const SizedBox(height: 12),
              Text(
                _l10n.translate(widget.source.emptyKey),
                textAlign: TextAlign.center,
                style: AppTypography.sans(
                  color: context.colors.textMuted,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return SliverStackGrid(
      stacks: _items,
      loading: firstLoad,
      showVisibility: widget.source.ownerView,
    );
  }

  Widget _footer() {
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Text(
              stackErrorMessage(_error!, _l10n),
              textAlign: TextAlign.center,
              style: AppTypography.sans(
                color: context.colors.textMuted,
                fontSize: 14,
              ),
            ),
            TextButton(
              onPressed: _loadMore,
              child: Text(_l10n.translate('retry')),
            ),
          ],
        ),
      );
    }
    if (_loading && !_replacing && _items.isNotEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: MbSpinner()),
      );
    }
    return const SizedBox(height: 40);
  }
}
