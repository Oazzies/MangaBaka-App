import 'package:flutter/widgets.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/features/profile/mixins/profile_data_mixin.dart';
import 'package:mangabaka_app/features/stacks/controllers/stack_status_controller.dart';
import 'package:mangabaka_app/features/stacks/services/stack_service.dart';
import 'package:mangabaka_app/features/stacks/widgets/my_stacks_entry_card.dart';

/// The My Stacks row, loaded again with the profile and each time the user's stacks change.
mixin MyStacksOwner<T extends StatefulWidget> on ProfileDataMixin<T> {
  final ValueNotifier<int> _refreshes = ValueNotifier(0);

  late final Listenable _changes = Listenable.merge([
    _refreshes,
    getIt<StackStatusController>().listsRevision,
  ]);

  Widget get myStacks =>
      MyStacksEntryCard(service: getIt<StackService>(), changes: _changes);

  @override
  Future<void> bootstrap() {
    _refreshes.value++;
    return super.bootstrap();
  }

  @override
  void dispose() {
    _refreshes.dispose();
    super.dispose();
  }
}
