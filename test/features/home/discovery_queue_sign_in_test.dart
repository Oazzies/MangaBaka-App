import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/home/controllers/discovery_queue_controller.dart';
import 'package:mangabaka_app/features/home/screens/discovery_queue_screen.dart';
import 'package:mangabaka_app/features/home/services/home_service.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fixtures.dart';
import '../../support/sideways_phone.dart';

class _Auth extends ChangeNotifier with Fake implements ProfileAuthService {
  bool _signedIn = false;
  Object? loginError;

  @override
  bool get isLoggedIn => _signedIn;

  @override
  Future<void> login() async {
    if (loginError != null) throw loginError!;
    signInElsewhere();
  }

  void signInElsewhere() {
    _signedIn = true;
    notifyListeners();
  }

  void profileArrived() => notifyListeners();
}

class _Home extends Fake implements HomeService {
  Object? error;
  int loads = 0;

  @override
  Future<ForYouReadiness?> fetchForYouReadiness({
    bool throwOnError = false,
  }) async {
    loads++;
    if (error != null) throw error!;
    return null;
  }

  @override
  Future<List<Series>> fetchForYou({
    int limit = 20,
    bool throwOnError = false,
  }) async => [for (var i = 1; i <= 3; i++) Fixtures.series(i)];

  @override
  void dispose() {}
}

class _Library extends Fake implements LibraryService {}

void main() {
  late _Auth auth;
  late _Home home;
  late DiscoveryQueueController controller;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    auth = _Auth();
    home = _Home();
    controller = DiscoveryQueueController(
      homeService: home,
      libraryService: _Library(),
      authService: auth,
    );
  });

  tearDown(() {
    controller.dispose();
    auth.dispose();
  });

  final signIn = find.text('SIGN_IN');
  final skip = find.text('DISCOVERY_QUEUE_SKIP');

  Future<void> open(WidgetTester tester) async {
    await controller.loadQueue();
    await tester.pumpWidget(
      MaterialApp(
        home: DiscoveryQueueScreen(
          controller: controller,
          previewBuilder: (_, _) => const SizedBox.shrink(),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('signed out, it offers to sign in and then fills the queue', (
    tester,
  ) async {
    await open(tester);

    expect(find.text('discovery_queue_sign_in'), findsOneWidget);
    expect(find.text('retry'), findsNothing);

    await tester.tap(signIn);
    await tester.pumpAndSettle();

    expect(signIn, findsNothing);
    expect(skip, findsOneWidget);
    expect(controller.totalCount, 3);
  });

  testWidgets('signing in somewhere else fills the queue too', (tester) async {
    await open(tester);

    auth.signInElsewhere();
    await tester.pumpAndSettle();

    expect(skip, findsOneWidget);
  });

  testWidgets('a cancelled sign-in leaves the button, without an error', (
    tester,
  ) async {
    auth.loginError = AuthCancelledException();
    await open(tester);

    await tester.tap(signIn);
    await tester.pumpAndSettle();

    expect(signIn, findsOneWidget);
    expect(find.text('login_failed_retry'), findsNothing);
    expect(home.loads, 0);
  });

  testWidgets('a queue that fails after signing in can be retried', (
    tester,
  ) async {
    home.error = Exception('offline');
    await open(tester);

    await tester.tap(signIn);
    await tester.pumpAndSettle();

    expect(signIn, findsNothing);
    expect(find.text('retry'), findsOneWidget);

    home.error = null;
    await tester.tap(find.text('retry'));
    await tester.pumpAndSettle();

    expect(skip, findsOneWidget);
  });

  testWidgets('later account news leaves your place in the queue alone', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(signIn);
    await tester.pumpAndSettle();
    await tester.tap(skip);
    await tester.pump();

    auth.profileArrived();
    await tester.pumpAndSettle();

    expect(controller.currentIndex, 1);
    expect(home.loads, 1);
  });

  for (final size in sidewaysPhones) {
    testWidgets('the sign-in button fits on a phone on its side: $size', (
      tester,
    ) async {
      turnSideways(tester, size);
      await open(tester);

      expect(tester.takeException(), isNull);
      expect(tester.getBottomLeft(signIn).dy, lessThan(size.height));
    });
  }
}
