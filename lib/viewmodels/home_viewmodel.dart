import 'package:flutter/foundation.dart';
import 'package:high_five/models/scope_option.dart';
import 'package:high_five/repositories/user_preferences_repository.dart';

class HomeViewModel extends ChangeNotifier {
  HomeViewModel(this._preferencesRepository);

  final UserPreferencesRepository _preferencesRepository;

  ScopeOption _scope = ScopeOption.world;
  bool _isLoading = true;
  String? _errorMessage;

  ScopeOption get scope => _scope;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> loadPreferences() async {
    try {
      _scope = await _preferencesRepository.loadScope();
      _errorMessage = null;
    } catch (_) {
      _scope = ScopeOption.world;
      _errorMessage = 'No se pudo cargar el alcance guardado.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> selectScope(ScopeOption option) async {
    await _preferencesRepository.saveScope(option);
    _scope = option;
    _errorMessage = null;
    notifyListeners();
  }
}