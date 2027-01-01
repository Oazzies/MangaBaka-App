import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/profile/services/auth/library_owner.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late int clears;
  late AppDatabase db;
  late bool clearFails;
  late LibraryOwner owner;

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    clears = 0;
    db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    clearFails = false;
    owner = LibraryOwner(() async {
      clears++;
      if (clearFails) throw StateError('disk full');
    }, db.unsentEditsDao);
  });

  Future<void> edit(String seriesId, String? account) => db.unsentEditsDao.save(
    UnsentEditsTableCompanion.insert(
      seriesId: seriesId,
      field: 'rating',
      value: '80',
      base: '70',
      editedAtMs: 1,
      account: Value(account),
    ),
  );

  Future<Map<String, String?>> edits() async => {
    for (final e in await db.unsentEditsDao.all()) e.seriesId: e.account,
  };

  Future<SharedPreferences> prefs() => SharedPreferences.getInstance();

  test('records the first owner without clearing', () async {
    SharedPreferences.setMockInitialValues({});

    await owner.reconcile('a');

    expect(clears, 0);
    expect((await prefs()).getString(LibraryOwner.ownerKey), 'a');
    expect(await owner.isUnverified(), isFalse);
  });

  test('an account keeps its own unsent edits and those from before it was '
      'known', () async {
    SharedPreferences.setMockInitialValues({LibraryOwner.ownerKey: 'b'});
    await edit('1', 'a');
    await edit('2', 'b');
    await edit('3', null);

    await owner.reconcile('b');
    expect(await edits(), {'2': 'b', '3': 'b'});
  });

  test('a sign-in is unsettled until its account is read', () async {
    SharedPreferences.setMockInitialValues({LibraryOwner.ownerKey: 'a'});
    await edit('1', 'a');
    await edit('2', null);

    final session = owner.session;
    await owner.signIn(() async {
      expect(await owner.isSettled(), isFalse);
      await owner.confirm('a');
    });
    expect(await owner.isSettled(), isFalse);
    expect(owner.session, isNot(session));
    expect(await edits(), {'1': 'a'});
    expect(clears, 1, reason: 'the library showed an edit of nobody known');

    await owner.reconcile('a');
    expect(await owner.isSettled(), isTrue);
    expect(await edits(), {'1': 'a'});
  });

  test('a remembered account is taken only when none is recorded', () async {
    SharedPreferences.setMockInitialValues({});
    await owner.adopt('a');
    expect(await owner.id(), 'a');
    await owner.adopt('b');
    expect(await owner.id(), 'a');

    SharedPreferences.setMockInitialValues({LibraryOwner.unverifiedKey: true});
    await owner.adopt('b');
    expect(await owner.id(), isNull);
    await owner.confirm('b');
    expect(await owner.id(), 'b');
  });

  test('an unknown account does not cost the unsent edits', () async {
    SharedPreferences.setMockInitialValues({LibraryOwner.ownerKey: 'a'});
    await edit('1', 'a');

    await owner.reconcile(null);
    expect(clears, 0);
    expect(await edits(), {'1': 'a'});
    expect(await owner.isSettled(), isFalse);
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
