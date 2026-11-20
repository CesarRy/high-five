import 'package:high_five/models/scope_option.dart';
import 'package:high_five/services/preferences_service.dart';

class UserPreferencesRepository {
  UserPreferencesRepository(this._preferencesService);

  final PreferencesService _preferencesService;

  Future<ScopeOption> loadScope() async {
    final savedValue = await _preferencesService.loadScopeValue();

    return ScopeOption.values.firstWhere(
          (option) => option.name == savedValue,
      orElse: () => ScopeOption.world,
    );
  }

  Future<void> saveScope(ScopeOption option) {
    return _preferencesService.saveScopeValue(option.name);
  }
}