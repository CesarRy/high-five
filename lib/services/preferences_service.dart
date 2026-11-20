import 'package:shared_preferences/shared_preferences.dart';

class PreferencesService {
  static const _scopeKey = 'user.scope';

  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  Future<String?> loadScopeValue() {
    return _preferences.getString(_scopeKey);
  }

  Future<void> saveScopeValue(String value) {
    return _preferences.setString(_scopeKey, value);
  }
}