import 'dart:async';

import 'package:flutter/widgets.dart';

/// Lets a page with unsaved changes ask before something outside it closes it: `popUntil` skips
/// [PopScope].
class UnsavedChanges extends StatefulWidget {
  /// Answers whether the page may close. Null when nothing would be lost.
  final Future<bool> Function()? confirmClose;

  final Widget child;

  const UnsavedChanges({
    super.key,
    required this.confirmClose,
    required this.child,
  });

  static final List<_UnsavedChangesState> _open = [];

  /// Runs [action], which closes the pages of [closing], at once when nothing in them would be
  /// lost, otherwise only if those pages agree.
  static void askThen(NavigatorState? closing, VoidCallback action) {
    final pages = [
      for (final page in _open.reversed)
        if (page.widget.confirmClose != null &&
            Navigator.maybeOf(page.context) == closing)
          page,
    ];
    if (pages.isEmpty) return action();
    if (pages.any((page) => page._asking)) return;
    unawaited(_ask(pages, action));
  }

  static Future<void> _ask(
    List<_UnsavedChangesState> pages,
    VoidCallback action,
  ) async {
    for (final page in pages) {
      if (!await page._mayClose()) return;
    }
    action();
  }

  @override
  State<UnsavedChanges> createState() => _UnsavedChangesState();
}

class _UnsavedChangesState extends State<UnsavedChanges> {
  bool _asking = false;

  Future<bool> _mayClose() async {
    final confirm = mounted ? widget.confirmClose : null;
    if (confirm == null) return true;
    _asking = true;
    try {
      return await confirm();
    } finally {
      _asking = false;
    }
  }

  @override
  void initState() {
    super.initState();
    UnsavedChanges._open.add(this);
  }

  @override
  void dispose() {
    UnsavedChanges._open.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
