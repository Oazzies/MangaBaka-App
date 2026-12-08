import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/stacks/controllers/stack_status_controller.dart';
import 'package:mangabaka_app/features/stacks/models/stack_status.dart';
import 'package:mangabaka_app/features/stacks/services/stack_service.dart';

class _Auth extends ChangeNotifier with Fake implements ProfileAuthService {
  bool loggedIn = true;
  @override
  bool get isLoggedIn => loggedIn;
  @override
  bool get hasStackScopes => loggedIn;

  void signOut() {
    loggedIn = false;
    notifyListeners();
  }
}

class _SlowStacks extends Fake implements StackService {
  final gate = Completer<void>();

  @override
  Future<Map<int, StackStatus>> status(Iterable<int> ids) async {
    await gate.future;
    return {for (final id in ids) id: StackStatus(id: id, hasVoted: true)};
  }

  @override
  Future<StackStatus> vote(int id) async {
    await gate.future;
    return StackStatus(id: id, hasVoted: true, voteCount: 9);
  }
}

void main() {
  late _SlowStacks service;
  late _Auth auth;
  late StackStatusController c;

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    service = _SlowStacks();
    auth = _Auth();
    c = StackStatusController(service: service, auth: auth);
  });

  tearDown(() async {
    c.dispose();
    await resetServiceLocator();
  });

  test('a status that lands after sign-out is dropped', () async {
    final pending = c.refresh([1]);
    auth.signOut();
    service.gate.complete();
    await pending;

    expect(c.of(1), isNull);
  });

  test('a batched status that lands after sign-out is dropped', () async {
    c.request([2]);
    await pumpEventQueue();
    auth.signOut();
    service.gate.complete();
    await pumpEventQueue();

    expect(c.of(2), isNull);
  });

  test('a vote answered after sign-out leaves nothing behind', () async {
    final pending = c.toggle(3, StackReaction.vote);
    auth.signOut();
    service.gate.complete();
    await pending;

    expect(c.of(3), isNull);
    expect(c.isBusy(3), isFalse);
  });
}
