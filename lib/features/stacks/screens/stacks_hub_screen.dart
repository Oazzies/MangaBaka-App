import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/network/paged_list.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/features/browse/controllers/browse_search.dart';
import 'package:mangabaka_app/features/browse/widgets/search/search_scaffold.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/shell/active_page_stack.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/browse/widgets/search/section_search_app_bar.dart';
import 'package:mangabaka_app/features/lists/widgets/list_search_field.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/stacks/controllers/stack_search_controller.dart';
import 'package:mangabaka_app/features/stacks/controllers/stack_status_controller.dart';
import 'package:mangabaka_app/features/stacks/models/stack_summary.dart';
import 'package:mangabaka_app/features/stacks/screens/stack_editor_screen.dart';
import 'package:mangabaka_app/features/stacks/screens/stacks_list_screen.dart';
import 'package:mangabaka_app/features/stacks/services/stack_exceptions.dart';
import 'package:mangabaka_app/features/stacks/services/stack_service.dart';
import 'package:mangabaka_app/features/profile/widgets/login/scope_gate.dart';
import 'package:mangabaka_app/features/stacks/widgets/stack_auth_gate.dart';
import 'package:mangabaka_app/features/stacks/widgets/stacks_hub_rails.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';

class StacksHubScreen extends StatefulWidget {
  const StacksHubScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(
    context,
  ).push(AppTransitions.slideRight(const StacksHubScreen()));

  @override
  State<StacksHubScreen> createState() => _StacksHubScreenState();
}

class _StacksHubScreenState extends State<StacksHubScreen> {
  late final StackService _service = getIt<StackService>();
  late final ProfileAuthService _auth = getIt<ProfileAuthService>();
  final LocalizationService _l10n = LocalizationService();

  late Future<PagedList<StackSummary>> _featured;
  late Future<PagedList<StackSummary>> _newest;
  Future<PagedList<StackSummary>>? _mine;
  Future<PagedList<StackSummary>>? _saved;
  Future<PagedList<StackSummary>>? _followed;
  ScopeAccess _access = ScopeAccess.signedOut;
  final StackSearchController _query = StackSearchController();
  String? _shownQuery;

  /// The desktop and phone bodies nest the pages differently; the key carries them across a switch.
  final GlobalKey _pagesKey = GlobalKey();

  /// Shared by the field on the desktop page and the one on the phone's.
  late final BrowseSearch _search = BrowseSearch(
    isSearching: () => _query.value.isNotEmpty,
    onExit: () => _query.submit(''),
  )..addListener(_rebuild);

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _auth.addListener(_onAuth);
    _revision.addListener(_onListsChanged);
    _load();
  }

  /// Held from initState: the locator may be reset before dispose runs.
  late final ValueNotifier<int> _revision =
      getIt<StackStatusController>().listsRevision;

  void _onListsChanged() {
    if (!mounted || _access != ScopeAccess.ready) return;
    setState(() {
      _mine = _track(_service.mine(limit: 12));
      _saved = _track(_service.saved(limit: 12));
      _followed = _track(_service.followed(limit: 12));
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _search.onDesktop = DesktopLayout.isActive(context);
  }

  @override
  void dispose() {
    _revision.removeListener(_onListsChanged);
    _auth.removeListener(_onAuth);
    _search
      ..removeListener(_rebuild)
      ..dispose();
    _query.dispose();
    super.dispose();
  }

  void _onAuth() {
    if (!mounted) return;
    if (stackAccess(_auth) != _access) setState(_load);
  }

  Future<PagedList<StackSummary>> _track(Future<PagedList<StackSummary>> f) =>
      f.then((page) {
        getIt<StackStatusController>().request(page.items.map((s) => s.id));
        return page;
      })..ignore();

  void _load() {
    _access = stackAccess(_auth);
    _featured = _track(_service.browse(featured: true, limit: 12));
    _newest = _track(_service.browse(limit: 24));
    final ready = _access == ScopeAccess.ready;
    _mine = ready ? _track(_service.mine(limit: 12)) : null;
    _saved = ready ? _track(_service.saved(limit: 12)) : null;
    _followed = ready ? _track(_service.followed(limit: 12)) : null;
  }

  Future<void> _refresh() async {
    setState(_load);
    try {
      await Future.wait([_featured, _newest]);
    } catch (e, st) {
      LoggingService.logger.warning('Failed to refresh stacks hub', e, st);
      if (mounted) {
        AppSnackBar.show(context, stackErrorMessage(e, _l10n), isError: true);
      }
    }
  }

  Future<void> _create() async {
    if (!await ensureStackAccess(context, _auth)) return;
    if (!mounted) return;
    await StackEditorScreen.open(context);
  }

  @override
  Widget build(BuildContext context) {
    final desktop = DesktopLayout.isActive(context);
    final pad = desktop
        ? DesktopTokens.pagePadding
        : AppConstants.horizontalPadding;
    final hub = StacksHubScroll(
      key: const ValueKey('stacks_hub_scroll'),
      feeds: StacksHubFeeds(
        featured: _featured,
        newest: _newest,
        mine: _mine,
        saved: _saved,
        followed: _followed,
      ),
      access: _access,
      auth: _auth,
      l10n: _l10n,
      desktop: desktop,
      pad: pad,
      gap: desktop ? DesktopTokens.sectionGap - 12 : 8.0,
      onReload: () => setState(_load),
      onRefresh: _refresh,
    );
    final pages = ValueListenableBuilder<String>(
      key: _pagesKey,
      valueListenable: _query,
      builder: (context, query, _) {
        if (query.isNotEmpty) _shownQuery = query;
        final shown = _shownQuery;
        return ActivePageStack(
          index: query.isEmpty ? 0 : 1,
          children: [
            hub,
            if (shown == null)
              const SizedBox.shrink()
            else
              StacksPagedView(
                source: StacksListSource.search(shown),
                service: _service,
                status: getIt<StackStatusController>(),
              ),
          ],
        );
      },
    );

    return SectionSearchScope(
      searching: !desktop && _search.isActive,
      onSearch: desktop ? _search.focus.requestFocus : _search.open,
      onExit: _search.exit,
      child: desktop ? _desktop(pages) : _phone(pages),
    );
  }

  Widget _desktop(Widget pages) => Scaffold(
    backgroundColor: context.colors.background,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DesktopPageHeader(
          leading: Navigator.of(context).canPop()
              ? DesktopIconButton(
                  icon: Icons.arrow_back_rounded,
                  onPressed: () => Navigator.of(context).maybePop(),
                )
              : null,
          title: _l10n.translate('stacks'),
          actions: [
            DesktopPillButton(
              label: _l10n.translate('stacks_create'),
              icon: Icons.add_rounded,
              primary: true,
              onPressed: _create,
            ),
          ],
        ),
        Expanded(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: DesktopTokens.maxPageWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      DesktopTokens.pagePadding,
                      0,
                      DesktopTokens.pagePadding,
                      12,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: ListSearchField(
                          controller: _search.text,
                          focusNode: _search.focus,
                          hint: _l10n.translate('stacks_search'),
                          onChanged: _query.onChanged,
                          onSubmitted: _query.submit,
                        ),
                      ),
                    ),
                  ),
                  Expanded(child: pages),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _phone(Widget pages) => SearchScaffold(
    search: _search,
    field: (context, onBack) => SectionSearchField(
      focusNode: _search.focus,
      controller: _search.text,
      hint: _l10n.translate('stacks_search'),
      onChanged: _query.onChanged,
      onSubmitted: _query.submit,
      onExit: onBack,
    ),
    title: _l10n.translate('stacks'),
    actions: [
      IconButton(
        tooltip: _l10n.translate('stacks_create'),
        icon: Icon(Icons.add_rounded, color: context.colors.text),
        onPressed: _create,
      ),
    ],
    maxWidth: double.infinity,
    margin: AppConstants.horizontalPadding,
    body: SafeArea(top: false, bottom: false, child: pages),
  );
}
