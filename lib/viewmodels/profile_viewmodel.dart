import 'package:flutter/foundation.dart';

import '../models/interest.dart';
import '../models/location_precision.dart';
import '../repositories/user_preferences_repository.dart';

/// E6: el perfil invisible. Todo se guarda en el teléfono; no hay perfil público.
class ProfileViewModel extends ChangeNotifier {
  ProfileViewModel(this._repository);

  final UserPreferencesRepository _repository;

  List<Interest> _interests = const [];
  LocationPrecision _precision = LocationPrecision.city;
  bool isLoading = true;
  String? errorMessage;

  List<Interest> get interests => _interests;
  LocationPrecision get precision => _precision;
  bool get isFull => _interests.length >= Interest.max;

  bool isSelected(Interest interest) => _interests.contains(interest);

  Future<void> load() async {
    try {
      _interests = await _repository.loadInterests();
      _precision = await _repository.loadPrecision();
      errorMessage = null;
    } catch (_) {
      errorMessage = 'No se pudo cargar tu perfil.';
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  /// E6-01: agrega o quita un interés. Con cinco elegidos, no deja agregar más.
  Future<void> toggle(Interest interest) async {
    final next = [..._interests];
    if (next.contains(interest)) {
      next.remove(interest);
    } else if (next.length >= Interest.max) {
      errorMessage = 'Puedes elegir hasta ${Interest.max} intereses.';
      notifyListeners();
      return;
    } else {
      next.add(interest);
    }
    await _save(() => _repository.saveInterests(next), () => _interests = next);
  }

  /// E6-03: «Tu ciudad» o «500 m». Reversible en cualquier momento.
  Future<void> setPrecision(LocationPrecision precision) async {
    if (precision == _precision) return;
    await _save(
      () => _repository.savePrecision(precision),
      () => _precision = precision,
    );
  }

  Future<void> _save(Future<void> Function() persist, void Function() apply) async {
    try {
      await persist();
      apply();
      errorMessage = null;
    } catch (_) {
      errorMessage = 'No se pudo guardar el cambio.';
    }
    notifyListeners();
  }
}
