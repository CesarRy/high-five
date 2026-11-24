import 'dart:math' as math;

/// E6: reglas puras de afinidad y distancia. Sin Firebase, para poder probarlas.
///
/// Algoritmo de afinidad (inicial y simple):
///   1. Solo son candidatas las solicitudes dentro de la ventana de encuentro.
///   2. Gana la que comparte más intereses.
///   3. Si empatan, gana la que presionó más cerca en el tiempo.
/// Sin intereses todas empatan en 0 y decide el tiempo, como antes.
abstract final class Affinity {
  /// Intereses en común, en el orden del primero.
  static List<String> shared(Iterable<Object?> mine, Iterable<Object?> theirs) {
    final other = theirs.whereType<String>().toSet();
    return mine.whereType<String>().where(other.contains).toSet().toList();
  }

  /// Ordena candidatas: más intereses compartidos primero; luego menor diferencia de tiempo.
  static int compareCandidates({
    required int sharedA,
    required int deltaA,
    required int sharedB,
    required int deltaB,
  }) {
    final byShared = sharedB.compareTo(sharedA);
    return byShared != 0 ? byShared : deltaA.compareTo(deltaB);
  }

  /// Distancia en km entre dos puntos (fórmula del haversine).
  static double distanceKm(double lat1, double lon1, double lat2, double lon2) {
    const radioTierraKm = 6371.0;
    double rad(double grados) => grados * math.pi / 180;
    final dLat = rad(lat2 - lat1);
    final dLon = rad(lon2 - lon1);
    final a = math.pow(math.sin(dLat / 2), 2) +
        math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLon / 2), 2);
    return 2 * radioTierraKm * math.asin(math.sqrt(a));
  }

  /// Distancia entre dos solicitudes usando solo lo que ambas permiten:
  /// los cuadros de 500 m si las dos eligieron «500 m»; si no, los centros de ciudad.
  /// Devuelve `null` si no se puede calcular.
  static ({double km, bool fine})? distanceBetween(
    Map<String, dynamic> a,
    Map<String, dynamic> b,
  ) {
    final fineA = _point(a['fineGeo']);
    final fineB = _point(b['fineGeo']);
    if (fineA != null && fineB != null) {
      return (km: distanceKm(fineA.$1, fineA.$2, fineB.$1, fineB.$2), fine: true);
    }
    final cityA = _point(a['cityGeo']);
    final cityB = _point(b['cityGeo']);
    if (cityA != null && cityB != null) {
      return (km: distanceKm(cityA.$1, cityA.$2, cityB.$1, cityB.$2), fine: false);
    }
    return null;
  }

  static (double, double)? _point(Object? value) {
    if (value is! Map) return null;
    final lat = value['lat'];
    final lon = value['lon'];
    if (lat is! num || lon is! num) return null;
    return (lat.toDouble(), lon.toDouble());
  }

  /// Texto para mostrar junto a los ms.
  static String formatDistance(double km, {required bool fine}) {
    if (!fine && km < 10) return 'en tu ciudad';
    if (km < 1) return '< 1 km';
    if (km < 10) return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
    final entero = km.round().toString();
    final conEspacios = entero.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ' ',
    );
    return '$conEspacios km';
  }
}
