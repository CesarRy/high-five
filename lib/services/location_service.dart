import 'dart:async' show TimeoutException;
import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

/// Lo único que la app sabe de dónde estás. Las coordenadas exactas nunca salen del teléfono.
class MiUbicacion {
  const MiUbicacion({
    required this.pais,
    this.ciudad,
    this.celda,
    this.centroCiudad,
    this.cuadro500m,
  });

  /// Código del país, por ejemplo `PE`.
  final String pais;

  /// Por ejemplo «Lima». `null` si no hay permiso de ubicación.
  final String? ciudad;

  /// Zona de ~5 km para el alcance «Cerca» (por ejemplo `-242_-1540`). `null` sin permiso.
  final String? celda;

  /// E6: el centro de tu ciudad (geocodificado), para calcular distancias. `null` sin ciudad.
  final ({double lat, double lon})? centroCiudad;

  /// E6: el centro de tu cuadro de ~500 m. Solo se envía si eliges «500 m».
  final ({double lat, double lon})? cuadro500m;
}

/// E5: convierte el GPS en país, ciudad y celda.
class LocationService {
  /// Pide permiso (solo la primera vez), lee el GPS y lo traduce.
  /// Si no hay permiso o algo falla, usa el país configurado en el teléfono.
  Future<MiUbicacion> obtener() async {
    try {
      // 1. Permiso.
      if (!await Geolocator.isLocationServiceEnabled()) return _respaldo();
      var permiso = await Geolocator.checkPermission();
      if (permiso == LocationPermission.denied) {
        permiso = await Geolocator.requestPermission();
      }
      if (permiso == LocationPermission.denied ||
          permiso == LocationPermission.deniedForever) {
        return _respaldo();
      }

      // 2. Posición aproximada (para una ciudad bastan unos kilómetros). Si el GPS no responde
      //    en 10 s, la última posición que conoce el teléfono.
      Position? posicion;
      try {
        posicion = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.low,
            timeLimit: Duration(seconds: 10),
          ),
        );
      } on TimeoutException {
        posicion = await Geolocator.getLastKnownPosition();
      }
      if (posicion == null) return _respaldo();

      // 3. Coordenadas → país y ciudad (lo hace el teléfono, en español).
      final lugar = (await Geocoding().placemarkFromCoordinates(
        posicion.latitude,
        posicion.longitude,
        locale: const Locale('es'),
      )).firstOrNull;

      debugPrint('Ubicación: ${lugar?.isoCountryCode} · ${lugar?.locality}');
      final pais = lugar?.isoCountryCode ?? _respaldo().pais;
      final ciudad = limpiarCiudad(
        lugar?.locality ??
            lugar?.subAdministrativeArea ??
            lugar?.administrativeArea,
      );
      return MiUbicacion(
        pais: pais,
        ciudad: ciudad,
        celda: celdaDe(posicion.latitude, posicion.longitude),
        centroCiudad: await _centroDe(ciudad, pais) ??
            centroDeCuadro(posicion.latitude, posicion.longitude, 0.05),
        cuadro500m: centroDeCuadro(posicion.latitude, posicion.longitude, 0.005),
      );
    } catch (error) {
      debugPrint('No se pudo obtener la ubicación: $error');
      return _respaldo();
    }
  }

  /// Sin GPS: el país de la configuración del teléfono, sin ciudad ni celda.
  MiUbicacion _respaldo() =>
      MiUbicacion(pais: PlatformDispatcher.instance.locale.countryCode ?? 'PE');

  /// Redondea a cuadros de 0,05° (~5 km): dos personas en el mismo cuadro están «cerca».
  /// Así solo viaja el número del cuadro, nunca la posición.
  static String celdaDe(double lat, double lon) =>
      '${(lat / 0.05).floor()}_${(lon / 0.05).floor()}';

  /// E6: el centro de la ciudad según el geocodificador del teléfono.
  Future<({double lat, double lon})?> _centroDe(String? ciudad, String pais) async {
    if (ciudad == null) return null;
    try {
      final lugar = (await Geocoding().locationFromAddress('$ciudad, $pais')).firstOrNull;
      return lugar == null ? null : (lat: lugar.latitude, lon: lugar.longitude);
    } catch (error) {
      debugPrint('No se pudo ubicar el centro de $ciudad: $error');
      return null;
    }
  }

  /// Centro del cuadro de `paso` grados que contiene el punto. Con 0,005° (~500 m)
  /// la posición real queda escondida dentro del cuadro.
  static ({double lat, double lon}) centroDeCuadro(
    double lat,
    double lon,
    double paso,
  ) {
    double centro(double valor) {
      final c = ((valor / paso).floor() + 0.5) * paso;
      return double.parse(c.toStringAsFixed(5));
    }

    return (lat: centro(lat), lon: centro(lon));
  }

  /// En Lima, Apple no devuelve la ciudad sino la región: «Departamento de Lima» → «Lima».
  static String? limpiarCiudad(String? nombre) {
    if (nombre == null || nombre.trim().isEmpty) return null;
    return nombre.trim().replaceFirst(
      RegExp(
        r'^(departamento|provincia|regi[oó]n)\s+(de\s+)?',
        caseSensitive: false,
      ),
      '',
    );
  }
}
