import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/screens/onboarding/onboarding_window.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_title_bar.dart';

const _channel = MethodChannel('window_manager');
const _screens = MethodChannel('dev.leanflutter.plugins/screen_retriever');

/// Also resets the queue, which must be created inside the test's own fake-clock zone.
List<MethodCall> _recordCalls(WidgetTester tester) {
  OnboardingWindow.debugReset();
  final calls = <MethodCall>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  // Unanswered, centring would wait on the engine, which a fake-clock test never pumps.
  messenger.setMockMethodCallHandler(
    _screens,
    (_) async => throw PlatformException(code: 'no-screen'),
  );
  messenger.setMockMethodCallHandler(_channel, (call) async {
    calls.add(call);
    return switch (call.method) {
      'isMaximized' || 'isFullScreen' => false,
      'isMaximizable' => true,
      'getBounds' => {'x': 0.0, 'y': 0.0, 'width': 1280.0, 'height': 720.0},
      _ => null,
    };
  });
  return calls;
}

Map<String, dynamic> _argsOf(List<MethodCall> calls, String method) =>
    Map<String, dynamic>.from(
      calls.lastWhere((c) => c.method == method).arguments as Map,
    );

void main() {
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  test('restored limits match what each platform plugin treats as unset', () {
    final windows = OnboardingWindow.restoredLimits(TargetPlatform.windows);
    expect(windows.min, isNull);
    expect(windows.max, isNull);

    final linux = OnboardingWindow.restoredLimits(TargetPlatform.linux);
    expect(linux.min, DesktopLayout.minWindowSize);
    expect(linux.max!.width, isNegative);
    expect(linux.max!.height, isNegative);

    final mac = OnboardingWindow.restoredLimits(TargetPlatform.macOS);
    expect(mac.min, DesktopLayout.minWindowSize);
    expect(mac.max!.width, greaterThan(100000));
  });

  testWidgets('exit restores the app minimum instead of zeroing the limits', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    final calls = _recordCalls(tester);

    await OnboardingWindow.enter();
    await OnboardingWindow.exit();

    final min = _argsOf(calls, 'setMinimumSize');
    expect(min['width'], DesktopLayout.minWindowSize.width);
    expect(min['height'], DesktopLayout.minWindowSize.height);
    final max = _argsOf(calls, 'setMaximumSize');
    expect(max['width'], -1);
    expect(max['height'], -1);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Windows leaves min and max to the runner', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final calls = _recordCalls(tester);

    await OnboardingWindow.enter();
    await OnboardingWindow.exit();

    expect(
      calls.map((c) => c.method),
      isNot(anyOf(contains('setMinimumSize'), contains('setMaximumSize'))),
    );
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('window buttons read maximizable only after onboarding exits', (
    tester,
  ) async {
    final calls = _recordCalls(tester);

    OnboardingWindow.exit();
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: DesktopWindowButtons())),
    );
    await OnboardingWindow.settled;
    await tester.pump();

    final methods = calls.map((c) => c.method).toList();
    expect(
      methods.indexOf('isMaximizable'),
      greaterThan(methods.lastIndexOf('setMaximizable')),
    );
  });
}
