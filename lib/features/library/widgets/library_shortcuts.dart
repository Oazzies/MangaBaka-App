import 'package:flutter/widgets.dart';
import 'package:mangabaka_app/shared/widgets/app_shortcuts.dart';

/// What the app's search and refresh keys do in the Library.
class LibraryShortcuts extends StatelessWidget {
  final VoidCallback onSearch;
  final VoidCallback onRefresh;
  final Widget child;

  const LibraryShortcuts({
    super.key,
    required this.onSearch,
    required this.onRefresh,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Actions(
    actions: <Type, Action<Intent>>{
      SearchIntent: CallbackAction<SearchIntent>(
        onInvoke: (_) {
          onSearch();
          return null;
        },
      ),
      RefreshIntent: CallbackAction<RefreshIntent>(
        onInvoke: (_) {
          onRefresh();
          return null;
        },
      ),
    },
    child: child,
  );
}
