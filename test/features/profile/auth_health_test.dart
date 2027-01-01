import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/network/backend_health_service.dart';
import 'package:mangabaka_app/features/profile/services/auth/auth_health.dart';

void main() {
  late BackendHealthService health;

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    health = BackendHealthService(failureThreshold: 1);
    getIt.registerSingleton<BackendHealthService>(health);
  });

  tearDown(() => health.dispose());

  test('a 4xx is an answer, a 5xx is an outage', () {
    reportAuthResponse('auth', 400);
    expect(health.status.value, BackendHealthStatus.healthy);

    reportAuthResponse('auth', 502);
    expect(health.isDown, isTrue);
  });

  test('only transport failures count among errors', () {
    reportAuthError('auth', const FormatException('bad body'));
    expect(health.isDown, isFalse);

    reportAuthError('auth', TimeoutException('slow'));
    expect(health.isDown, isTrue);
  });

  test('recognises transport errors', () {
    expect(isTransportError(const SocketException('x')), isTrue);
    expect(isTransportError(http.ClientException('x')), isTrue);
    expect(isTransportError(StateError('x')), isFalse);
  });

  test('a sign-in the user closed is no failure', () {
    PlatformException failed(String code, String? message) =>
        PlatformException(code: code, message: message);
    const code = 'authorize_and_exchange_code_failed';
    expect(isCancelledSignIn(failed(code, 'User cancelled flow')), isTrue);
    expect(isCancelledSignIn(failed('user_cancelled', 'Canceled')), isTrue);
    expect(isCancelledSignIn(failed(code, 'Network error')), isFalse);
    expect(isCancelledSignIn(failed('other', 'User cancelled')), isFalse);
    expect(isCancelledSignIn(StateError('cancelled')), isFalse);
  });
}
