import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/adaptive_sheet.dart';
import 'package:mangabaka_app/core/widgets/design/mb_screen_header.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';

/// A page on phones, where the keyboard would resize a bottom sheet's viewport; a dialog elsewhere.
Future<T?> showAdaptiveForm<T>({
  required BuildContext context,
  required String title,
  required WidgetBuilder builder,
  bool scrollable = true,
  bool tall = false,
  BoxConstraints? constraints,
}) {
  if (prefersDialogSheet(context, tall: tall)) {
    return showAdaptiveSheet<T>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      constraints: constraints,
      builder: builder,
    );
  }
  return Navigator.of(context).push<T>(
    AppTransitions.slideUp(
      AdaptiveFormPage(title: title, scrollable: scrollable, builder: builder),
    ),
  );
}

class AdaptiveFormPage extends StatelessWidget {
  final String title;
  final bool scrollable;
  final WidgetBuilder builder;

  const AdaptiveFormPage({
    super.key,
    required this.title,
    required this.builder,
    this.scrollable = true,
  });

  /// True inside a page, where a form drops its sheet chrome (handle, title row, rounded surface).
  static bool isPage(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_AdaptiveFormPageScope>() !=
      null;

  @override
  Widget build(BuildContext context) {
    // The Scaffold already resizes for the keyboard; the form's own inset would count it twice.
    final body = MediaQuery.removeViewInsets(
      context: context,
      removeBottom: true,
      child: _AdaptiveFormPageScope(child: Builder(builder: builder)),
    );
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: mbScreenAppBar(title: title),
      body: SafeArea(
        top: false,
        child: scrollable ? SingleChildScrollView(child: body) : body,
      ),
    );
  }
}

class _AdaptiveFormPageScope extends InheritedWidget {
  const _AdaptiveFormPageScope({required super.child});

  @override
  bool updateShouldNotify(_AdaptiveFormPageScope oldWidget) => false;
}

/// A full-height picker inside [showAdaptiveForm]: bare in a page, which has its own app bar;
/// in a dialog, under a title row whose [closeLabel] button closes it.
class AdaptiveFormFrame extends StatelessWidget {
  static const double dialogMaxHeight = 640;

  final String title;
  final String closeLabel;
  final Widget child;

  const AdaptiveFormFrame({
    super.key,
    required this.title,
    required this.closeLabel,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (AdaptiveFormPage.isPage(context)) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: child,
      );
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: dialogMaxHeight),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: AppTypography.sans(
                      color: context.colors.text,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(closeLabel),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}
