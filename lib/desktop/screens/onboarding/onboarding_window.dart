import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:window_manager/window_manager.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';

class OnboardingWindow {
  OnboardingWindow._();

  /// Tall enough for the app's minimum window height.
  static const Size size = Size(1040, 720);

  static Size? _previousSize;

  static Future<void> _pending = Future.value();

  /// Completes once the last [enter] or [exit] has finished changing the window.
  static Future<void> get settled => _pending;

  /// A future made outside a widget test's fake-clock zone never settles inside it.
  @visibleForTesting
  static void debugReset() {
    _pending = Future.value();
    _previousSize = null;
  }

  /// Null leaves the limit alone: the Windows runner enforces the minimum in WM_GETMINMAXINFO,
  /// which also shadows window_manager's own min and max.
  @visibleForTesting
  static ({Size? min, Size? max}) restoredLimits(TargetPlatform platform) =>
      switch (platform) {
        TargetPlatform.windows => (min: null, max: null),
        // AppKit takes the size literally, so "no maximum" is a size no screen reaches.
        TargetPlatform.macOS => (
          min: DesktopLayout.minWindowSize,
          max: const Size(1e7, 1e7),
        ),
        // window_manager's Linux plugin clears a hint only for negative values.
        _ => (min: DesktopLayout.minWindowSize, max: const Size(-1, -1)),
      };

  static Future<void> enter() => _queue(_enter);

  static Future<void> exit() => _queue(_exit);

  static Future<void> _queue(Future<void> Function() step) =>
      _pending = _pending.then((_) => step(), onError: (Object _) => step());

  static Future<void> _enter() async {
    try {
      if (await windowManager.isFullScreen()) {
        await windowManager.setFullScreen(false);
      }
      if (await windowManager.isMaximized()) {
        await windowManager.unmaximize();
      }
      _previousSize ??= await windowManager.getSize();
      await windowManager.setResizable(false);
      await windowManager.setMaximizable(false);
      // layout-ok: window_manager's size limits differ per platform plugin, not per layout
      if (defaultTargetPlatform != TargetPlatform.windows) {
        await windowManager.setMinimumSize(size);
        await windowManager.setMaximumSize(size);
      }
      await windowManager.setSize(size);
      await windowManager.center();
    } on Exception catch (e) {
      // Window sizing is cosmetic; onboarding works in any window.
      LoggingService.logger.fine('Onboarding window sizing failed: $e');
    }
  }

  static Future<void> _exit() async {
    try {
      // layout-ok: window_manager's size limits differ per platform plugin, not per layout
      final limits = restoredLimits(defaultTargetPlatform);
      if (limits.min case final min?) await windowManager.setMinimumSize(min);
      if (limits.max case final max?) await windowManager.setMaximumSize(max);
      await windowManager.setResizable(true);
      await windowManager.setMaximizable(true);
      final previous = _previousSize;
      _previousSize = null;
      if (previous != null) {
        await windowManager.setSize(previous);
        await windowManager.center();
      }
    } on Exception catch (e) {
      LoggingService.logger.fine('Onboarding window restore failed: $e');
    }
  }
}
