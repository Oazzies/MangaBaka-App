import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/core/widgets/mb_drawer.dart';
import 'package:mangabaka_app/core/widgets/mb_drawer_app_bar.dart';
import 'package:mangabaka_app/features/library/services/library_bulk_service.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/lists/controllers/library_list_detail_controller.dart';
import 'package:mangabaka_app/features/lists/controllers/library_lists_controller.dart';
import 'package:mangabaka_app/features/lists/models/library_list.dart';
import 'package:mangabaka_app/features/lists/screens/library_list_screen.dart';
import 'package:mangabaka_app/features/lists/screens/library_lists_phone_layout.dart';
import 'package:mangabaka_app/features/lists/screens/library_lists_wide_layout.dart';
import 'package:mangabaka_app/features/lists/services/library_lists_service.dart';
import 'package:mangabaka_app/features/lists/widgets/library_list_flows.dart';
import 'package:mangabaka_app/features/lists/widgets/library_lists_pane.dart';
import 'package:mangabaka_app/features/lists/widgets/sign_in_prompt.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/series/services/series_list_deps.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';

/// Every list. On phones an opened list slides over them; from [wideBreakpoint] it sits beside them.
class LibraryListsScreen extends StatefulWidget {
  static const double wideBreakpoint = 720;

  final LibraryListsService service;
  final LibraryService library;
  final ProfileAuthService auth;
  final SeriesSearchService? search;

  /// Without it a list's selection only offers "Remove from list".
  final LibraryBulkService? bulk;

  const LibraryListsScreen({
    super.key,
    required this.service,
    required this.library,
    required this.auth,
    this.search,
    this.bulk,
  });

  static Future<void> open(BuildContext context) => showMbDrawer<void>(
    context: context,
    builder: (_) => LibraryListsScreen(
      service: getIt<LibraryListsService>(),
      library: getIt<LibraryService>(),
      auth: getIt<ProfileAuthService>(),
      search: getIt<SeriesSearchService>(),
      bulk: LibraryBulkService.forAccount(
        auth: () => getIt<ProfileAuthService>(),
        library: getIt<LibraryService>(),
      ),
    ),
  );

  @override
  State<LibraryListsScreen> createState() => _LibraryListsScreenState();
}

class _LibraryListsScreenState extends State<LibraryListsScreen>
    with SingleTickerProviderStateMixin {
  late final LibraryListsController _lists = LibraryListsController(
    service: widget.service,
    library: widget.library,
  );
  late final LibraryListFlows _flows = LibraryListFlows(
    _lists,
    search: widget.search,
    auth: widget.auth,
  );
  late final SeriesListDeps _deps = SeriesListDeps.fromLocator();

  LibraryListDetailController? _detail;

  /// How far a phone has slid from the lists to the opened one.
  late final AnimationController _slide;
  bool _opened = false;

  bool _signedIn = false;

  @override
  void initState() {
    super.initState();
    _slide = AnimationController(
      vsync: this,
      duration: AppMotion.slow,
      reverseDuration: AppMotion.base,
    );
    _lists.addListener(_onLists);
    widget.auth.addListener(_onAuth);
    _signedIn = widget.auth.isLoggedIn;
    if (_signedIn) _lists.refresh();
  }

  @override
  void dispose() {
    widget.auth.removeListener(_onAuth);
    _lists.removeListener(_onLists);
    _detail?.dispose();
    _slide.dispose();
    _lists.dispose();
    super.dispose();
  }

  void _onAuth() {
    if (widget.auth.isLoggedIn == _signedIn || !mounted) return;
    setState(() => _signedIn = widget.auth.isLoggedIn);
    if (_signedIn) _lists.refresh();
  }

  /// The wide layout opens the first list rather than leave its right pane blank.
  void _ensureActive() {
    if (_detail != null || !_lists.isLoaded) return;
    final first = _lists.visible.firstOrNull;
    if (first == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _detail == null) _activate(first);
    });
  }

  /// A deleted list leaves with the slide on a phone, and leaves the wide layout's pane empty.
  void _onLists() {
    final detail = _detail;
    if (detail == null || !_lists.isLoaded) return;
    if (_lists.byId(detail.listId) != null) return;
    _close().then((_) {
      if (!mounted || _detail != detail) return;
      setState(() => _detail = null);
      detail.dispose();
    });
  }

  Future<void> _close() async {
    if (!_opened) return;
    setState(() => _opened = false);
    await _slide.reverse();
  }

  void _activate(LibraryList list) {
    if (_detail?.listId == list.id) return;
    final previous = _detail;
    setState(() {
      _detail = LibraryListDetailController(
        lists: _lists,
        listId: list.id,
        bulk: widget.bulk,
      );
    });
    previous?.dispose();
  }

  void _openOnPhone(LibraryList list) {
    FocusManager.instance.primaryFocus?.unfocus();
    _activate(list);
    setState(() => _opened = true);
    _slide.forward();
  }

  void _back({required bool wide}) {
    final detail = _detail;
    if (detail != null && detail.isSelecting) {
      detail.clearSelection();
    } else if (_opened && !wide) {
      _close();
    } else {
      _lists.clearSelection();
    }
  }

  Future<void> _create({required bool wide}) async {
    final created = await _flows.create(context);
    if (created != null && wide && mounted) _activate(created);
  }

  @override
  Widget build(BuildContext context) => DerivedLayoutBuilder<bool>(
    derive: (c) => c.maxWidth >= LibraryListsScreen.wideBreakpoint,
    builder: (context, wide) => ListenableBuilder(
      listenable: Listenable.merge([_lists, ?_detail]),
      builder: (context, _) => PopScope(
        canPop:
            !_lists.isSelecting &&
            !(_detail?.isSelecting ?? false) &&
            (wide || !_opened),
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _back(wide: wide);
        },
        child: wide || !_signedIn
            ? _page(context, wide: wide)
            : LibraryListsPhoneLayout(
                slide: _slide,
                lists: _page(context, wide: false),
                detail: _detail == null
                    ? null
                    : LibraryListScreen(
                        key: ValueKey('list_screen_${_detail!.listId}'),
                        controller: _detail!,
                        flows: _flows,
                        deps: _deps,
                        onBack: () => _back(wide: false),
                      ),
              ),
      ),
    ),
  );

  Widget _page(BuildContext context, {required bool wide}) {
    final l10n = LocalizationService();
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: mbDrawerAppBar(
        context,
        title: l10n.translate('lists'),
        actions: [
          if (wide && _signedIn)
            IconButton(
              tooltip: l10n.translate('lists_new'),
              icon: const Icon(Icons.add_rounded),
              onPressed: () => _create(wide: true),
            ),
          const SizedBox(width: 4),
        ],
      ),
      // The selection bar takes the bottom edge while selecting.
      floatingActionButton: wide || !_signedIn || _lists.isSelecting
          ? null
          : FloatingActionButton.extended(
              key: const ValueKey('lists_new_fab'),
              onPressed: () => _create(wide: false),
              backgroundColor: context.colors.accent,
              foregroundColor: context.colors.onAccent,
              icon: const Icon(Icons.add_rounded),
              label: Text(l10n.translate('lists_new')),
            ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: !_signedIn
            ? SignInPrompt(auth: widget.auth)
            : wide
            ? _wide()
            : LibraryListsPane(
                lists: _lists,
                flows: _flows,
                onOpen: _openOnPhone,
              ),
      ),
    );
  }

  Widget _wide() {
    _ensureActive();
    return LibraryListsWideLayout(
      lists: _lists,
      flows: _flows,
      detail: _detail,
      deps: _deps,
      onOpen: _activate,
    );
  }
}
