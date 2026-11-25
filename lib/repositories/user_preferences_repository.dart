import 'package:high_five/models/instagram_handle.dart';
import 'package:high_five/models/interest.dart';
import 'package:high_five/models/location_precision.dart';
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

  /// E6-01: intereses del perfil invisible (máximo [Interest.max]).
  Future<List<Interest>> loadInterests() async {
    final names = await _preferencesService.loadInterestValues();
    return Interest.fromNames(names).take(Interest.max).toList();
  }

  Future<void> saveInterests(List<Interest> interests) {
    return _preferencesService.saveInterestValues([
      for (final interest in interests.take(Interest.max)) interest.name,
    ]);
  }

  /// E6-03: por defecto, «Tu ciudad».
  Future<LocationPrecision> loadPrecision() async {
    final savedValue = await _preferencesService.loadPrecisionValue();
    return LocationPrecision.values.firstWhere(
      (option) => option.name == savedValue,
      orElse: () => LocationPrecision.city,
    );
  }

  Future<void> savePrecision(LocationPrecision precision) {
    return _preferencesService.savePrecisionValue(precision.name);
  }

  /// E7-03: la sala vigente, para recuperarla al volver a abrir la app.
  Future<String?> loadRoom() => _preferencesService.loadRoomValue();

  Future<void> saveRoom(String? code) => _preferencesService.saveRoomValue(code);

  /// E8-01: Instagram opcional. Vive solo en el teléfono; sale de él únicamente
  /// cuando la persona toca «Conectar» en un encuentro.
  Future<String?> loadInstagram() async {
    final saved = await _preferencesService.loadInstagramValue();
    return saved == null ? null : InstagramHandle.normalize(saved);
  }

  /// Guarda el usuario ya normalizado, o lo borra con `null`.
  Future<void> saveInstagram(String? handle) =>
      _preferencesService.saveInstagramValue(handle);
}
