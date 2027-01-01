import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/network/paged_list.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/profile/widgets/login/scope_gate.dart';
import 'package:mangabaka_app/features/stacks/models/stack_summary.dart';
import 'package:mangabaka_app/features/stacks/screens/my_stacks_screen.dart';
import 'package:mangabaka_app/features/stacks/screens/stacks_list_screen.dart';
import 'package:mangabaka_app/features/stacks/widgets/stack_auth_gate.dart';
import 'package:mangabaka_app/features/stacks/widgets/stacks_grid.dart';
import 'package:mangabaka_app/features/stacks/widgets/stacks_hub_newest_slivers.dart';
import 'package:mangabaka_app/features/stacks/widgets/stacks_load_states.dart';

class StacksHubFeeds {
  final Future<PagedList<StackSummary>> featured;
  final Future<PagedList<StackSummary>> newest;
  final Future<PagedList<StackSummary>>? mine;
  final Future<PagedList<StackSummary>>? saved;
  final Future<PagedList<StackSummary>>? followed;

  const StacksHubFeeds({
    required this.featured,
    required this.newest,
    this.mine,
    this.saved,
    this.followed,
  });
}

class StacksHubScroll extends StatelessWidget {
  final StacksHubFeeds feeds;
  final ScopeAccess access;
  final ProfileAuthService auth;
  final LocalizationService l10n;
  final bool desktop;
  final double pad;
  final double gap;
  final VoidCallback onReload;
  final Future<void> Function() onRefresh;

  const StacksHubScroll({
    super.key,
    required this.feeds,
    required this.access,
    required this.auth,
    required this.l10n,
    required this.desktop,
    required this.pad,
    required this.gap,
    required this.onReload,
    required this.onRefresh,
  });

  Widget _section(
    String title,
    Future<PagedList<StackSummary>>? future, {
    VoidCallback? onViewAll,
    bool showVisibility = false,
  }) => SliverToBoxAdapter(
    child: Padding(
      padding: EdgeInsets.only(
        left: desktop ? pad : 0,
        right: desktop ? pad : 0,
        bottom: gap,
      ),
      child: future == null
          ? const SizedBox.shrink()
          : KeptStacksBuilder(
              future: future,
              builder: (context, stacks, load) => StacksRail(
                title: title,
                stacks: stacks,
                loading: load.connectionState != ConnectionState.done,
                onViewAll: onViewAll,
                showVisibility: showVisibility,
              ),
            ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    void openList(StacksListSource source) =>
        StacksListScreen.open(context, source);
    return RefreshIndicator(
      color: context.colors.accent,
      onRefresh: onRefresh,
      child: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverToBoxAdapter(child: SizedBox(height: desktop ? 4 : 8)),
          if (access != ScopeAccess.ready)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(pad, 0, pad, 24),
              sliver: SliverToBoxAdapter(
                child: ScopeAccessPrompt(
                  gate: stacksScopeGate,
                  access: access,
                  auth: auth,
                  signedOutMessage: l10n.translate('stacks_hub_sign_in_body'),
                  onReady: onReload,
                ),
              ),
            ),
          _section(
            l10n.translate('stacks_mine'),
            feeds.mine,
            showVisibility: true,
            onViewAll: () => MyStacksScreen.open(context),
          ),
          _section(
            l10n.translate('stacks_featured'),
            feeds.featured,
            onViewAll: () => openList(const StacksListSource.featured()),
          ),
          _section(
            l10n.translate('stacks_followed'),
            feeds.followed,
            onViewAll: () => openList(const StacksListSource.followed()),
          ),
          _section(
            l10n.translate('stacks_saved'),
            feeds.saved,
            onViewAll: () => openList(const StacksListSource.saved()),
          ),
          ...buildStacksHubNewestSlivers(
            context,
            desktop: desktop,
            pad: pad,
            newest: feeds.newest,
            l10n: l10n,
            onRetry: onReload,
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 48)),
        ],
      ),
    );
  }
}
