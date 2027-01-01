import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/stacks/controllers/stack_status_controller.dart';
import 'package:mangabaka_app/features/stacks/models/stack_enums.dart';
import 'package:mangabaka_app/features/stacks/models/stack_summary.dart';
import 'package:mangabaka_app/features/stacks/models/stacks_list_source.dart';
import 'package:mangabaka_app/features/stacks/services/stack_exceptions.dart';
import 'package:mangabaka_app/features/stacks/services/stack_service.dart';
import 'package:mangabaka_app/features/stacks/widgets/stacks_grid.dart';
import 'package:mangabaka_app/features/stacks/widgets/stacks_load_states.dart';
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

  List<StackSummary> _items = const [];
  int _page = 0;
  bool _hasNext = true;
  bool _loading = false;
  bool _retrying = false;
  Object? _error;

  /// The next answer takes the place of the list instead of adding to it.
  bool _replacing = false;
  int _pagesToReplace = 1;

  /// The list on screen belongs to another sort, filter or source.
  bool _outdated = false;

  late StackSort _sort = widget.source.defaultSort;
  StackSpoilerFilter _spoilers = StackSpoilerFilter.exclude;

  /// Bumped on every reset so a page from a superseded query is dropped.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_maybeLoadMore);
    if (widget.source.personal) _revision.addListener(reload);
    _load();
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
    _restart(otherList: true);
  }

  @override
  void dispose() {
    if (widget.source.personal) _revision.removeListener(reload);
    _scroll.dispose();
    super.dispose();
  }

  /// Loads as much again as was on screen, so the reader keeps their place.
  void reload() => _restart(pages: _outdated ? 1 : math.max(1, _page));

  Future<void> _restart({int pages = 1, bool otherList = false}) async {
    if (!mounted) return;
    setState(() {
      _generation++;
      _loading = false;
      _retrying = false;
      _replacing = true;
      _pagesToReplace = pages;
      _outdated = _outdated || otherList;
    });
    await _load();
  }

  Future<void> _load() async {
    if (_loading || !(_replacing || _hasNext)) return;
    final generation = _generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    final stacks = <StackSummary>[if (!_replacing) ..._items];
    var page = _replacing ? 0 : _page;
    final last = _replacing ? _pagesToReplace : page + 1;
    var hasNext = true;
    try {
      while (hasNext && page < last) {
        final next = await widget.source.load(
          widget.service,
          page + 1,
          sort: _sort,
          spoilers: _spoilers,
        );
        if (!mounted || generation != _generation) return;
        final seen = stacks.map((s) => s.id).toSet();
        stacks.addAll(next.items.where((s) => seen.add(s.id)));
        widget.status.request(next.items.map((s) => s.id));
        hasNext = next.hasNext;
        page++;
      }
      setState(() => _show(stacks, page, hasNext: hasNext));
      WidgetsBinding.instance.addPostFrameCallback((_) => _maybeLoadMore());
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        if (_outdated) _show(const [], 0, hasNext: true);
        _loading = false;
        _retrying = false;
        _error = e;
      });
    }
  }

  void _show(List<StackSummary> stacks, int page, {required bool hasNext}) {
    if (_outdated && _scroll.hasClients) _scroll.jumpTo(0);
    _items = stacks;
    _page = page;
    _hasNext = hasNext;
    _loading = false;
    _retrying = false;
    _replacing = false;
    _outdated = false;
  }

  void _retry() {
    _retrying = true;
    _pagesToReplace = math.max(1, _page);
    _load();
  }

  void _maybeLoadMore() {
    if (!mounted || !_scroll.hasClients || _error != null) return;
    final p = _scroll.position;
    if (p.maxScrollExtent - p.pixels < _loadAhead) _load();
  }

  Future<void> _refresh() async => unawaited(
    _restart().then((_) {
      final error = _error;
      if (!mounted || error == null || _items.isEmpty) return;
      AppSnackBar.show(context, stackErrorMessage(error, _l10n), isError: true);
    }),
  );

  /// Nothing is known yet about the list that was asked for.
  bool get _waiting => _loading && _items.isEmpty && (_page == 0 || _outdated);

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
        physics: const AlwaysScrollableScrollPhysics(),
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
                    _restart(otherList: true);
                  },
                  onSpoilersChanged: (s) {
                    if (s == _spoilers) return;
                    _spoilers = s;
                    _restart(otherList: true);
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
                  child: _loading && _replacing && !_waiting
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
    if (_items.isEmpty && !_waiting && _error == null) {
      return SliverToBoxAdapter(
        child: StacksEmpty(textKey: widget.source.emptyKey),
      );
    }
    return SliverStackGrid(
      stacks: _items,
      loading: _waiting,
      showVisibility: widget.source.ownerView,
    );
  }

  Widget _footer() {
    final error = _error;
    if (error != null) return StacksLoadError(error: error, onRetry: _retry);
    if (_loading && _items.isNotEmpty && (!_replacing || _retrying)) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: MbSpinner()),
      );
    }
    return const SizedBox(height: 40);
  }
}
