import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// An expired session keeps the library, but the sync watermark outlives it: a different account
/// would get only an incremental catch-up, merged with the previous account's entries.
class LibraryOwner {
  static const ownerKey = '${AppConstants.prefixStorageKey}library_owner_id';
  static const unverifiedKey =
      '${AppConstants.prefixStorageKey}library_owner_unverified';

  final Future<void> Function() _clearLibrary;
  final UnsentEditsDao? _edits;
  final _logger = LoggingService.logger;

  LibraryOwner(this._clearLibrary, this._edits);

  /// Null while a sign-in replaces the tokens: one read then can be of either account.
  Object? _session = Object();
  Future<void>? _lastChange;

  /// Another one after each sign-in and sign-out: an account read before that says nothing. Never
  /// the same twice during a sign-in.
  Object get session => _session ?? Object();

  /// Completes when no sign-in is replacing the tokens. Null when none is.
  Future<void>? get signInDone => _lastChange;

  /// Until the account behind the tokens that [storeTokens] stores is read, nothing of the local
  /// library is sent with them.
  Future<void> signIn(Future<void> Function() storeTokens) =>
      _inTurn(() => _replaceTokens(storeTokens));

  /// Runs [change] on the stored tokens, unless they are no longer those of [session].
  Future<void> changeTokens(Object session, Future<void> Function() change) =>
      _inTurn(() async {
        if (session == this.session) await change();
      });

  /// Of two changes at once the storage would end up with tokens of both.
  Future<void> _inTurn(Future<void> Function() change) {
    final run = _lastChange?.then((_) => change()) ?? change();
    late final Future<void> done;
    done = run.then((_) {}, onError: (Object _) {}).whenComplete(() {
      if (identical(_lastChange, done)) _lastChange = null;
    });
    _lastChange = done;
    return run;
  }

  Future<void> _replaceTokens(Future<void> Function() storeTokens) async {
    final prefs = await SharedPreferences.getInstance();
    _session = null;
    try {
      final wasUnknown = await isUnverified() && await id() == null;
      await prefs.setBool(unverifiedKey, true);
      // Nobody knows whose the library is then, nor whose the edits it shows.
      final unclaimed = await _edits?.removeUnclaimed() ?? 0;
      if (wasUnknown || unclaimed > 0) await _tryClear();
      await storeTokens();
    } finally {
      _session = Object();
      // Again: a profile read just before may have settled the earlier account.
      await prefs.setBool(unverifiedKey, true);
    }
  }

  /// [id] as the server names it for [session], which says nothing once another one began.
  Future<void> confirm(String id, Object session) async {
    if (await isUnverified() || await this.id() == null) {
      await reconcile(id, session);
    }
  }

  /// [id] as the device remembers it, for a session from before owners were recorded.
  Future<void> adopt(String id) async {
    if (!await isUnverified() && await this.id() == null) await reconcile(id);
  }

  /// Throws while the library may hold another account's entries, also after [loadAccount].
  Future<void> ensure(Future<void> Function() loadAccount) async {
    if (await isSettled()) return;
    await loadAccount();
    if (await isSettled()) return;
    throw AuthException(
      message: 'Local library may belong to another account',
      code: 'LIBRARY_OWNER_UNVERIFIED',
    );
  }

  /// A null [id] means the account could not be read: the library is cleared rather than risk a
  /// merge, and the owner is recorded on the next profile load. With unsent edits in it the library
  /// stays, and syncs only once that load tells whose it is.
  Future<void> reconcile(String? id, [Object? session]) async {
    bool isOutdated() => session != null && session != this.session;
    try {
      final prefs = await SharedPreferences.getInstance();
      final previous = prefs.getString(ownerKey);
      if (id == null || id.isEmpty) {
        await prefs.setBool(unverifiedKey, true);
        if (previous != null && !await _hasEdits() && await _tryClear()) {
          await prefs.remove(ownerKey);
        }
        return;
      }
      if (isOutdated()) return;
      if (previous != null && previous != id) {
        _logger.info('Different account signed in; clearing local library');
        if (!await _tryClear()) {
          await prefs.setBool(unverifiedKey, true);
          return;
        }
      }
      if (isOutdated()) return;
      await prefs.setString(ownerKey, id);
      // Only now: one saved before is still for the earlier owner.
      await _claimEdits(id);
      if (!isOutdated()) await prefs.remove(unverifiedKey);
    } catch (e) {
      _logger.warning('Could not reconcile library owner: $e');
    }
  }

  Future<bool> isUnverified() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(unverifiedKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// False while the local library may still hold another account's entries: the owner is
  /// recorded but could not be confirmed or cleared.
  Future<bool> isSettled() async {
    final prefs = await SharedPreferences.getInstance();
    return !(prefs.getBool(unverifiedKey) ?? false) ||
        prefs.getString(ownerKey) == null;
  }

  /// Null until the account was read once.
  Future<String?> id() async =>
      (await SharedPreferences.getInstance()).getString(ownerKey);

  /// Never throws: the session is gone already.
  Future<void> signOut() async {
    _session = Object();
    try {
      await _edits?.clear();
    } catch (e, st) {
      _logger.warning('Could not drop the unsent edits on logout', e, st);
    }
    try {
      if (await _tryClear()) await forget();
    } catch (e, st) {
      _logger.warning('Could not forget the library owner', e, st);
    }
  }

  Future<void> forget() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(ownerKey);
    await prefs.remove(unverifiedKey);
  }

  Future<bool> _hasEdits() async =>
      (await _edits?.all())?.isNotEmpty ?? false;

  /// What is left after a failure is still never sent: each edit names its account.
  Future<void> _claimEdits(String id) async {
    try {
      await _edits?.claim(id);
    } catch (e, st) {
      _logger.warning('Could not claim the unsent edits', e, st);
    }
  }

  Future<bool> _tryClear() async {
    try {
      await _clearLibrary();
      return true;
    } catch (e, st) {
      _logger.warning('Could not clear the local library', e, st);
      return false;
    }
  }
}
