import 'package:flutter/foundation.dart' show debugPrint, protected;
import 'package:geocoding/geocoding.dart';

import '../models/encounter_record.dart';

/// E11: convierte «Tokio, JP» en el centro de esa ciudad, con el geocodificador
/// del propio teléfono (lo mismo que hace `LocationService` con tu ciudad).
///
/// Solo recibe nombres de ciudad que ya llegaron reducidos (E5), así que el
/// resultado nunca es la posición de una persona.
class CityGeocoder {
  final _cache = <String, GeoPoint?>{};

  /// `null` si no hay ciudad, no hay red o el geocodificador no la encuentra.
  Future<GeoPoint?> centerOf(String? city, String? countryCode) async {
    if (city == null || city.trim().isEmpty) return null;
    final address = countryCode == null ? city : '$city, $countryCode';
    if (_cache.containsKey(address)) return _cache[address];

    try {
      final place = (await lookup(address)).firstOrNull;
      final center = place == null
          ? null
          : (lat: place.latitude, lon: place.longitude);
      _cache[address] = center;
      return center;
    } catch (error) {
      // Sin caché: si fue por falta de red, se vuelve a intentar la próxima vez.
      debugPrint('No se pudo ubicar el centro de $address: $error');
      return null;
    }
  }

  /// Separado para poder reemplazarlo en los tests.
  @protected
  Future<List<Location>> lookup(String address) =>
      Geocoding().locationFromAddress(address);
}
