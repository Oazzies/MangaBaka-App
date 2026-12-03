import 'package:flutter/material.dart';
import 'package:mangabaka_app/features/navigation/widgets/nav_rail_scope.dart';
import 'package:mangabaka_app/features/profile/screens/settings_screen.dart';

class SettingsAppBarButton extends StatelessWidget {
  const SettingsAppBarButton({super.key});

  @override
  Widget build(BuildContext context) {
    if (NavRailScope.isPresent(context)) return const SizedBox.shrink();
    return IconButton(
      icon: const Icon(Icons.settings_outlined),
      onPressed: () => SettingsScreen.show(context),
    );
  }
}
