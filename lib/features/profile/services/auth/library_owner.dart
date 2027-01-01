import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// An expired session keeps the library, but the sync watermark outlives it: a different account
/// would get only an incremental catch-up, merged with the previous account's entries.
class LibraryOwner {
  static const ownerKey = '${AppConstants.prefixStorageKey}library_owner_id';
  static const unverifiedKey =
      '${AppConstants.prefixStorageKey}library_owner_unverified';

  final Future<void> Function() _clearLibrary;

  /// Drops the unsent changes of every account but the given one.
  final Future<void> Function(String id) _keepEditsOf;
  final _logger = LoggingService.logger;

  LibraryOwner(this._clearLibrary, this._keepEditsOf);

  /// A null [id] means the account could not be read: the library is cleared rather than risk a
  /// merge, and the owner is recorded on the next profile load.
  Future<void> reconcile(String? id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final previous = prefs.getString(ownerKey);
      if (id == null || id.isEmpty) {
        await prefs.setBool(unverifiedKey, true);
        if (previous != null && await _tryClear()) {
          await prefs.remove(ownerKey);
        }
        return;
      }
      await _dropOtherEdits(id);
      if (previous != null && previous != id) {
        _logger.info('Different account signed in; clearing local library');
        if (!await _tryClear()) {
          await prefs.setBool(unverifiedKey, true);
          return;
        }
      }
      await prefs.setString(ownerKey, id);
      await prefs.remove(unverifiedKey);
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

  Future<void> forget() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(ownerKey);
    await prefs.remove(unverifiedKey);
  }

  /// What is left after a failure is still never sent: each edit names its account.
  Future<void> _dropOtherEdits(String id) async {
    try {
      await _keepEditsOf(id);
    } catch (e, st) {
      _logger.warning('Could not drop the edits of other accounts', e, st);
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
