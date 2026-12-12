import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/features/source_lookup/models/source_link.dart';
import 'package:mangabaka_app/features/source_lookup/models/source_lookup_exception.dart';
import 'package:mangabaka_app/features/source_lookup/services/source_lookup_service.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';

/// Opens the series behind a shared tracker link; only the newest share ever opens.
class SharedSeriesOpener {
  static final _logger = LoggingService.logger;

  /// Long enough to outlast a slow lookup; the answer replaces it.
  static const Duration _pendingToast = Duration(seconds: 8);

  final SourceLookupService _lookup;
  int _generation = 0;

  SharedSeriesOpener(this._lookup);

  void supersede() => _generation++;

  @visibleForTesting
  Future<Series?> resolveLatest(SourceLink link) async {
    final generation = ++_generation;
    try {
      final series = await _lookup.resolve(link);
      return generation == _generation ? series : null;
    } catch (_) {
      if (generation != _generation) return null;
      rethrow;
    }
  }

  Future<void> open(BuildContext context, SourceLink link) async {
    _logger.info('SharedSeriesOpener: resolving $link');
    AppSnackBar.show(
      context,
      LocalizationService().translate('share_opening'),
      kind: ToastKind.info,
      duration: _pendingToast,
    );
    try {
      final series = await resolveLatest(link);
      final current = AppConstants.navigatorKey.currentContext;
      if (series == null || current == null || !current.mounted) return;
      ScaffoldMessenger.maybeOf(current)?.hideCurrentSnackBar();
      Navigator.of(
        current,
        rootNavigator: true,
      ).push(AppTransitions.slideUp(SeriesDetailScreen(series: series)));
    } catch (e) {
      _logger.info('SharedSeriesOpener: $link did not open: $e');
      final current = AppConstants.navigatorKey.currentContext;
      if (current == null || !current.mounted) return;
      final key = e is SourceLookupException
          ? e.failure.messageKey
          : ErrorMessages.keyFor(e);
      AppSnackBar.show(
        current,
        LocalizationService().translate(key),
        isError: true,
      );
    }
  }
}
