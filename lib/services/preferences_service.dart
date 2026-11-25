import 'package:shared_preferences/shared_preferences.dart';

class PreferencesService {
  static const _scopeKey = 'user.scope';
  static const _interestsKey = 'user.interests';
  static const _precisionKey = 'user.locationPrecision';
  static const _roomKey = 'user.room';
  static const _instagramKey = 'user.instagram';

  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  Future<String?> loadScopeValue() {
    return _preferences.getString(_scopeKey);
  }

  Future<void> saveScopeValue(String value) {
    return _preferences.setString(_scopeKey, value);
  }

  Future<List<String>> loadInterestValues() async {
    return await _preferences.getStringList(_interestsKey) ?? const [];
  }

  Future<void> saveInterestValues(List<String> values) {
    return _preferences.setStringList(_interestsKey, values);
  }

  Future<String?> loadPrecisionValue() {
    return _preferences.getString(_precisionKey);
  }

  Future<void> savePrecisionValue(String value) {
    return _preferences.setString(_precisionKey, value);
  }

  Future<String?> loadRoomValue() {
    return _preferences.getString(_roomKey);
  }

  Future<void> saveRoomValue(String? value) {
    return value == null
        ? _preferences.remove(_roomKey)
        : _preferences.setString(_roomKey, value);
  }

  Future<String?> loadInstagramValue() {
    return _preferences.getString(_instagramKey);
  }

  Future<void> saveInstagramValue(String? value) {
    return value == null
        ? _preferences.remove(_instagramKey)
        : _preferences.setString(_instagramKey, value);
  }
}
