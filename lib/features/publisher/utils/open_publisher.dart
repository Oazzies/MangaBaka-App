import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/browse/screens/browse_results_screen.dart';
import 'package:mangabaka_app/features/publisher/models/publisher.dart';
import 'package:mangabaka_app/features/publisher/screens/publisher_detail_screen.dart';
import 'package:mangabaka_app/features/publisher/services/publisher_search_service.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';

final Set<String> _lookingUp = {};

/// For a publisher known only by name: the library stores names, not ids.
/// A second tap while the lookup runs is dropped, or it would push the page twice.
Future<void> openPublisherByName(BuildContext context, String name) async {
  final key = name.toLowerCase();
  if (!_lookingUp.add(key)) return;
  final Publisher? match;
  try {
    match = await _findByName(name);
  } finally {
    _lookingUp.remove(key);
  }
  if (!context.mounted) return;
  if (match != null && match.id.isNotEmpty) {
    PublisherDetailScreen.open(context, id: match.id, publisher: match);
    return;
  }
  Navigator.of(context).push(
    AppTransitions.slideRight(
      BrowseResultsScreen(sortType: name, sortBy: 'name_asc', publisher: name),
    ),
  );
}

Future<Publisher?> _findByName(String name) async {
  try {
    final found = await getIt<PublisherSearchService>().searchPublishers(
      query: name,
      limit: 5,
    );
    for (final p in found) {
      if (p.name.toLowerCase() == name.toLowerCase()) return p;
    }
  } catch (e) {
    LoggingService.logger.warning('Publisher lookup for "$name" failed: $e');
  }
  return null;
}
