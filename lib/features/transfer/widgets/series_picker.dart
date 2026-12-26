import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/latest_request.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/core/widgets/mb_drawer.dart';
import 'package:mangabaka_app/core/widgets/mb_drawer_app_bar.dart';
import 'package:mangabaka_app/features/lists/widgets/list_search_field.dart';
import 'package:mangabaka_app/features/lists/widgets/series_pick_row.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';
import 'package:mangabaka_app/features/series/utils/series_labels.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';

/// Any series on MangaBaka, searched by hand.
Future<Series?> showSeriesPicker(
  BuildContext context, {
  required SeriesSearchService search,
  String initialQuery = '',
}) => showMbDrawer<Series>(
  context: context,
  builder: (_) => SeriesPicker(search: search, initialQuery: initialQuery),
);

class SeriesPicker extends StatefulWidget {
  final SeriesSearchService search;
  final String initialQuery;

  const SeriesPicker({super.key, required this.search, this.initialQuery = ''});

  @override
  State<SeriesPicker> createState() => _SeriesPickerState();
}

class _SeriesPickerState extends State<SeriesPicker> {
  static const int _minQuery = 2;

  final LatestRequest _latest = LatestRequest();
  Timer? _debounce;
  List<Series> _results = const [];
  bool _loading = false;

  /// Why there are no results, or null while there is nothing to say about it.
  String? _message;

  @override
  void initState() {
    super.initState();
    _search(widget.initialQuery);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(value));
  }

  Future<void> _search(String value) async {
    final query = value.trim();
    final ticket = _latest.begin();
    if (query.length < _minQuery) {
      setState(() {
        _results = const [];
        _loading = false;
        _message = null;
      });
      return;
    }
    setState(() => _loading = true);
    List<Series> results = const [];
    String? message;
    try {
      results = await widget.search.searchSeriesByName(query);
      if (results.isEmpty) message = 'no_results';
    } catch (e, st) {
      LoggingService.logger.warning('Import: series search failed', e, st);
      message = 'error_network';
    }
    if (!mounted || !_latest.isCurrent(ticket)) return;
    setState(() {
      _results = results;
      _loading = false;
      _message = message;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.colors.background,
    appBar: mbDrawerAppBar(
      context,
      title: TransferLabels.tr('transfer_find_series'),
    ),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          child: ListSearchField(
            hint: TransferLabels.tr('lists_search_all'),
            initial: widget.initialQuery,
            autofocus: true,
            onChanged: _onChanged,
          ),
        ),
        Expanded(child: _body(context)),
      ],
    ),
  );

  Widget _body(BuildContext context) {
    if (_results.isEmpty) {
      return Center(
        child: _loading
            ? const MbSpinner()
            : Text(
                _message == null ? '' : TransferLabels.tr(_message!),
                style: AppTypography.sans(color: context.colors.textMuted),
              ),
      );
    }
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        8,
        0,
        8,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: _results.length,
      itemBuilder: (context, i) => SeriesPickRow(
        key: ValueKey('picker_${_results[i].id}'),
        series: _results[i],
        meta: SeriesLabels.summary(_results[i]),
        trailing: Icon(
          Icons.chevron_right_rounded,
          color: context.colors.textMuted,
        ),
        onTap: () => Navigator.of(context).pop(_results[i]),
      ),
    );
  }
}
