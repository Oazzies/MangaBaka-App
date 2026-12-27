import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/lists/controllers/library_list_detail_controller.dart';
import 'package:mangabaka_app/features/lists/controllers/library_lists_controller.dart';
import 'package:mangabaka_app/features/lists/screens/library_list_screen.dart';
import 'package:mangabaka_app/features/lists/screens/library_lists_screen.dart';
import 'package:mangabaka_app/features/lists/services/library_lists_service.dart';
import 'package:mangabaka_app/features/lists/widgets/library_list_flows.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/series/models/series_collection.dart';
import 'package:mangabaka_app/features/series/services/series_list_deps.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';

final smokeCollection = SeriesCollection(
  id: '1',
  title: 'A Long Collection Title That Wraps',
  format: 'tankobon',
  type: 'manga',
  status: 'ongoing',
  medium: 'print',
  publisherName: 'Publisher',
  editionName: 'Standard Edition',
  countMain: 3,
);

Widget libraryListsScreen() => LibraryListsScreen(
  service: getIt<LibraryListsService>(),
  library: getIt<LibraryService>(),
  auth: getIt<ProfileAuthService>(),
  search: getIt<SeriesSearchService>(),
);

/// Owns the controller the lists page would otherwise hand the list screen.
class LibraryListHost extends StatefulWidget {
  const LibraryListHost({super.key});

  @override
  State<LibraryListHost> createState() => _LibraryListHostState();
}

class _LibraryListHostState extends State<LibraryListHost> {
  late final LibraryListsController _lists = LibraryListsController(
    service: getIt<LibraryListsService>(),
    library: getIt<LibraryService>(),
  );
  late final LibraryListFlows _flows = LibraryListFlows(_lists);
  late final LibraryListDetailController _detail = LibraryListDetailController(
    lists: _lists,
    listId: 700,
  );

  @override
  void dispose() {
    _detail.dispose();
    _lists.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LibraryListScreen(
    controller: _detail,
    flows: _flows,
    deps: SeriesListDeps.fromLocator(),
    onBack: () => Navigator.of(context).maybePop(),
  );
}
