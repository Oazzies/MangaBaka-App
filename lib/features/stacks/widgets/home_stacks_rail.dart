import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/stacks/models/stack_summary.dart';
import 'package:mangabaka_app/features/stacks/screens/stacks_hub_screen.dart';
import 'package:mangabaka_app/features/stacks/widgets/stacks_grid.dart';

class HomeStacksRail extends StatelessWidget {
  final List<StackSummary> stacks;

  /// False: nothing is featured, so these are the newest stacks.
  final bool featured;
  final bool loading;

  const HomeStacksRail({
    super.key,
    required this.stacks,
    required this.featured,
    required this.loading,
  });

  @override
  Widget build(BuildContext context) => StacksRail(
    title: LocalizationService().translate(
      featured ? 'stacks_home_featured' : 'stacks_home_new',
    ),
    stacks: stacks,
    loading: loading,
    onViewAll: () => StacksHubScreen.open(context),
  );
}
