part of 'profile_api.dart';

class _ProfileApiStore {
  static const _mineKey = '${AppConstants.prefixStorageKey}my_profile_details';
  static const _catalogKey = '${AppConstants.prefixStorageKey}badge_catalog';

  ({String owner, ProfileDetails details})? _mine;
  List<BadgeDefinition>? catalog;

  ProfileDetails? mine(String owner) =>
      _mine?.owner == owner ? _mine?.details : null;

  Future<void> rememberMine(
    String owner,
    Map<String, dynamic> data,
    ProfileDetails details,
  ) async {
    _mine = (owner: owner, details: details);
    await _write(_mineKey, jsonEncode({'owner': owner, 'data': data}));
  }

  Future<void> rememberCatalog(
    Object? json,
    List<BadgeDefinition> parsed,
  ) async {
    catalog = parsed;
    await _write(_catalogKey, jsonEncode(json));
  }

  Future<void> forgetMine() async {
    _mine = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_mineKey);
    } catch (e, st) {
      ProfileApi._logger.warning('Could not forget the profile header', e, st);
    }
  }

  Future<void> restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final mine = prefs.getString(_mineKey);
      if (mine != null && _mine == null) {
        final saved = jsonDecode(mine);
        if (saved case {
          'owner': final String owner,
          'data': final Map<String, dynamic> data,
        }) {
          _mine = (owner: owner, details: ProfileDetails.fromJson(data));
        }
      }
      final badges = prefs.getString(_catalogKey);
      if (badges != null && catalog == null) {
        catalog = parseDataList(jsonDecode(badges), BadgeDefinition.fromJson);
      }
    } catch (e, st) {
      ProfileApi._logger.warning('Saved profile header unreadable', e, st);
    }
  }

  Future<void> _write(String key, String value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, value);
    } catch (e, st) {
      ProfileApi._logger.warning('Could not save $key', e, st);
    }
  }
}
