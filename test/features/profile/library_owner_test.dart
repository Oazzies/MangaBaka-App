import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/profile/services/auth/library_owner.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late int clears;
  late List<String> kept;
  late bool clearFails;
  late LibraryOwner owner;

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    clears = 0;
    kept = [];
    clearFails = false;
    owner = LibraryOwner(() async {
      clears++;
      if (clearFails) throw StateError('disk full');
    }, (id) async => kept.add(id));
  });

  Future<SharedPreferences> prefs() => SharedPreferences.getInstance();

  test('records the first owner without clearing', () async {
    SharedPreferences.setMockInitialValues({});

    await owner.reconcile('a');

    expect(clears, 0);
    expect((await prefs()).getString(LibraryOwner.ownerKey), 'a');
    expect(await owner.isUnverified(), isFalse);
  });

  test('an account keeps only its own unsent edits', () async {
    SharedPreferences.setMockInitialValues({LibraryOwner.ownerKey: 'a'});

    await owner.reconcile(null);
    expect(kept, isEmpty);
    await owner.reconcile('b');
    expect(kept, ['b']);
  });

  test('clears for a different owner, then records it', () async {
    SharedPreferences.setMockInitialValues({LibraryOwner.ownerKey: 'a'});

    await owner.reconcile('b');

    expect(clears, 1);
    expect((await prefs()).getString(LibraryOwner.ownerKey), 'b');
  });

  test('records nothing when the clear fails', () async {
    SharedPreferences.setMockInitialValues({LibraryOwner.ownerKey: 'a'});
    clearFails = true;

    await owner.reconcile('b');

    expect((await prefs()).getString(LibraryOwner.ownerKey), 'a');
    expect(await owner.isUnverified(), isTrue);
  });

  test(
    'an unknown account clears a previous library and stays unverified',
    () async {
      SharedPreferences.setMockInitialValues({LibraryOwner.ownerKey: 'a'});

      await owner.reconcile(null);

      expect(clears, 1);
      expect((await prefs()).getString(LibraryOwner.ownerKey), isNull);
      expect(await owner.isUnverified(), isTrue);
    },
  );

  test('is unsettled while a failed clear leaves another owner', () async {
    SharedPreferences.setMockInitialValues({LibraryOwner.ownerKey: 'a'});
    clearFails = true;

    await owner.reconcile('b');

    expect(await owner.isSettled(), isFalse);
  });

  test('is settled once an unknown account emptied the library', () async {
    SharedPreferences.setMockInitialValues({LibraryOwner.ownerKey: 'a'});

    await owner.reconcile(null);

    expect(await owner.isSettled(), isTrue);
  });

  test('forget drops both keys', () async {
    SharedPreferences.setMockInitialValues({
      LibraryOwner.ownerKey: 'a',
      LibraryOwner.unverifiedKey: true,
    });

    await owner.forget();

    expect((await prefs()).getKeys(), isEmpty);
  });
}
