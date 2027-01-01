import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/network/paged_list.dart';
import 'package:mangabaka_app/core/widgets/design/mb_screen_header.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/stacks/models/stack_summary.dart';
import 'package:mangabaka_app/features/stacks/screens/stacks_list_screen.dart';
import 'package:mangabaka_app/features/stacks/widgets/stacks_grid.dart';
import 'package:mangabaka_app/features/stacks/widgets/stacks_load_states.dart';

List<Widget> buildStacksHubNewestSlivers(
  BuildContext context, {
  required bool desktop,
  required double pad,
  required Future<PagedList<StackSummary>> newest,
  required LocalizationService l10n,
  required VoidCallback onRetry,
}) => [
  SliverPadding(
    padding: EdgeInsets.fromLTRB(desktop ? pad : 0, 0, desktop ? pad : 0, 0),
    sliver: SliverToBoxAdapter(
      child: desktop
          ? DesktopSectionTitle(
              title: l10n.translate('stacks_new'),
              trailing: DesktopPillButton(
                label: l10n.translate('view_all'),
                onPressed: () => StacksListScreen.open(
                  context,
                  const StacksListSource.newest(),
                ),
              ),
            )
          : MbSectionHeader(
              title: l10n.translate('stacks_new'),
              onAction: () => StacksListScreen.open(
                context,
                const StacksListSource.newest(),
              ),
            ),
    ),
  ),
  KeptStacksBuilder(
    future: newest,
    builder: (context, stacks, load) {
      final loading = load.connectionState != ConnectionState.done;
      final error = load.error;
      return SliverMainAxisGroup(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: pad),
            sliver: SliverStackGrid(stacks: stacks, loading: loading),
          ),
          if (error != null && !loading)
            SliverToBoxAdapter(
              child: StacksLoadError(error: error, onRetry: onRetry),
            )
          else if (error != null && stacks.isNotEmpty)
            const SliverPadding(
              padding: EdgeInsets.all(24),
              sliver: SliverToBoxAdapter(child: Center(child: MbSpinner())),
            ),
        ],
      );
    },
  ),
];
