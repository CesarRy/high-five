import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../models/encounter_record.dart';
import '../repositories/encounter_repository.dart';
import '../services/city_geocoder.dart';

enum MapStatus { loading, ready, error }

/// Una ciudad de tus encuentros: un pin «×N» en el mapa y una fila del ranking.
class CityStat {
  const CityStat({
    required this.city,
    required this.countryCode,
    required this.encounters,
    this.center,
  });

  /// `null` si el encuentro llegó sin ciudad.
  final String? city;
  final String? countryCode;

  /// Del más reciente al más antiguo.
  final List<EncounterRecord> encounters;

  /// Centro de la ciudad. `null` si todavía no se pudo ubicar: entonces sale en
  /// el ranking pero no en el mapa.
  final GeoPoint? center;

  int get count => encounters.length;
  DateTime get latest => encounters.first.happenedAt;
  String get label => city ?? 'Ciudad desconocida';
}

/// Un arco: de tu ciudad a la ciudad del encuentro. [count] = cuántas veces.
class EncounterArc {
  const EncounterArc(this.from, this.to, this.count);

  final GeoPoint from;
  final GeoPoint to;
  final int count;
}

/// E11: el mapa y el ranking salen **solo** de la bitácora local; nada se sube.
class MapViewModel extends ChangeNotifier {
  MapViewModel({
    required EncounterRepository repository,
    CityGeocoder? geocoder,
  }) : _repository = repository,
       _geocoder = geocoder ?? CityGeocoder() {
    _changes = _repository.changes.listen((_) {
      if (!_backfilling) unawaited(load());
    });
  }

  final EncounterRepository _repository;
  final CityGeocoder _geocoder;
  late final StreamSubscription<void> _changes;

  MapStatus status = MapStatus.loading;
  String? errorMessage;

  /// E11-03: ciudades ordenadas de más a menos encuentros.
  List<CityStat> ranking = const [];
  List<EncounterArc> arcs = const [];

  /// Se pone en `true` si los mosaicos del mapa no cargan (sin red).
  bool tilesOffline = false;

  bool get isEmpty => status == MapStatus.ready && ranking.isEmpty;

  /// Las ciudades que sí tienen pin.
  List<CityStat> get pins => [
    for (final stat in ranking)
      if (stat.center != null) stat,
  ];

  bool _backfilling = false;
  final _triedGeocoding = <String>{};

  Future<void> load() async {
    if (status == MapStatus.error) {
      status = MapStatus.loading;
      notifyListeners();
    }

    final List<EncounterRecord> encounters;
    try {
      encounters = await _repository.getAll();
    } catch (error) {
      debugPrint('No se pudo leer la bitácora para el mapa: $error');
      errorMessage = 'No pudimos leer tu bitácora.';
      status = MapStatus.error;
      _notify();
      return;
    }

    ranking = buildRanking(encounters);
    arcs = buildArcs(encounters);
    errorMessage = null;
    status = MapStatus.ready;
    _notify();

    unawaited(_backfillCityCenters(encounters));
  }

  /// Los choques que aún no tienen el centro de la ciudad del otro (por ejemplo,
  /// los guardados sin red o antes de E11) se ubican ahora, una sola vez.
  Future<void> _backfillCityCenters(List<EncounterRecord> encounters) async {
    if (_backfilling) return;
    final pending = [
      for (final e in encounters)
        if (e.partnerCityGeo == null &&
            e.city != null &&
            _triedGeocoding.add(e.matchId))
          e,
    ];
    if (pending.isEmpty) return;

    _backfilling = true;
    var found = 0;
    try {
      for (final encounter in pending) {
        if (_disposed) return;
        final center = await _geocoder.centerOf(
          encounter.city,
          encounter.countryCode,
        );
        if (center == null) continue;
        await _repository.setPartnerCityGeo(encounter.matchId, center);
        found++;
      }
    } catch (error) {
      debugPrint('No se pudieron ubicar las ciudades del mapa: $error');
    } finally {
      _backfilling = false;
    }
    if (found > 0 && !_disposed) await load();
  }

  void markTilesOffline() {
    if (tilesOffline) return;
    tilesOffline = true;
    _notify();
  }

  /// E11-03: agrupa por ciudad y país; desempata por el encuentro más reciente.
  /// Los choques sin ciudad van juntos al final.
  static List<CityStat> buildRanking(List<EncounterRecord> encounters) {
    final groups = <String, List<EncounterRecord>>{};
    for (final e in encounters) {
      groups.putIfAbsent(_cityKey(e), () => []).add(e);
    }

    final stats = [
      for (final list in groups.values)
        CityStat(
          city: list.first.city,
          countryCode: list.first.countryCode,
          encounters: list
            ..sort((a, b) => b.happenedAt.compareTo(a.happenedAt)),
          center: list
              .map((e) => e.partnerCityGeo)
              .firstWhere((g) => g != null, orElse: () => null),
        ),
    ];

    stats.sort((a, b) {
      // «Ciudad desconocida» no es un lugar: siempre al final.
      if ((a.city == null) != (b.city == null)) return a.city == null ? 1 : -1;
      final byCount = b.count.compareTo(a.count);
      if (byCount != 0) return byCount;
      final byDate = b.latest.compareTo(a.latest);
      if (byDate != 0) return byDate;
      return a.label.compareTo(b.label);
    });
    return stats;
  }

  /// E11-02: un arco por cada par (tu ciudad → su ciudad). Sin alguno de los dos
  /// centros no hay arco: nunca se inventa un punto.
  static List<EncounterArc> buildArcs(List<EncounterRecord> encounters) {
    final counts = <String, EncounterArc>{};
    for (final e in encounters) {
      final from = e.myCityGeo;
      final to = e.partnerCityGeo;
      if (from == null || to == null) continue;
      final key = '${from.lat},${from.lon}>${to.lat},${to.lon}';
      final previous = counts[key];
      counts[key] = EncounterArc(from, to, (previous?.count ?? 0) + 1);
    }
    return counts.values.toList();
  }

  /// El arco listo para dibujar: uno o dos tramos con longitudes dentro de
  /// [-180, 180]. Si cruza el antimeridiano (Lima → Tokio por el Pacífico), se
  /// parte en el borde del mapa para no dar la vuelta al mundo por el otro lado.
  static List<List<GeoPoint>> arcSegments(GeoPoint from, GeoPoint to) {
    final segments = <List<GeoPoint>>[[]];
    GeoPoint? previous;
    for (final raw in arcPoints(from, to)) {
      final point = (lat: raw.lat, lon: _wrapLon(raw.lon));
      if (previous != null && (point.lon - previous.lon).abs() > 180) {
        // Punto exacto donde toca el borde, a cada lado.
        final edge = previous.lon > 0 ? 180.0 : -180.0;
        final crossLon = point.lon + (edge > 0 ? 360 : -360);
        final t = (edge - previous.lon) / (crossLon - previous.lon);
        final lat = previous.lat + (point.lat - previous.lat) * t;
        segments.last.add((lat: lat, lon: edge));
        segments.add([(lat: lat, lon: -edge)]);
      }
      segments.last.add(point);
      previous = point;
    }
    return segments;
  }

  /// Encuadre inicial que muestra todos los [points] en una pantalla de [size].
  ///
  /// A diferencia de un encuadre «de mínimo a máximo», si los puntos quedan más
  /// cerca cruzando el Pacífico (Lima y Tokio), centra la vista en el Pacífico.
  static ({GeoPoint center, double zoom}) cameraFor(
    List<GeoPoint> points,
    ({double width, double height}) size, {
    double padding = 56,
    double minZoom = 1,
    double maxZoom = 6,
  }) {
    if (points.isEmpty) return (center: (lat: 15, lon: -40), zoom: 1.5);
    if (points.length == 1) {
      return (center: points.single, zoom: math.min(4, maxZoom));
    }

    // Longitudes tal cual o «desenrolladas» (+360 a las negativas): la que ocupe menos.
    List<double> lons(bool shifted) => [
      for (final p in points) shifted && p.lon < 0 ? p.lon + 360 : p.lon,
    ];
    double span(List<double> l) => l.reduce(math.max) - l.reduce(math.min);
    final plain = lons(false);
    final shifted = lons(true);
    final best = span(shifted) < span(plain) ? shifted : plain;
    final minLon = best.reduce(math.min);
    final maxLon = best.reduce(math.max);

    // Latitud en proyección Mercator (la del mapa), para que el alto cuadre.
    double y(double lat) {
      final rad = lat.clamp(-85.0, 85.0) * math.pi / 180;
      return math.log(math.tan(math.pi / 4 + rad / 2));
    }

    final ys = [for (final p in points) y(p.lat)];
    final minY = ys.reduce(math.min);
    final maxY = ys.reduce(math.max);

    final width = math.max(size.width - 2 * padding, 1.0);
    final height = math.max(size.height - 2 * padding, 1.0);
    double log2(double v) => math.log(v) / math.ln2;
    final zoomX = maxLon > minLon
        ? log2(width * 360 / (256 * (maxLon - minLon)))
        : maxZoom;
    final zoomY = maxY > minY
        ? log2(height * 2 * math.pi / (256 * (maxY - minY)))
        : maxZoom;

    final midY = (minY + maxY) / 2;
    return (
      center: (
        lat: (2 * math.atan(math.exp(midY)) - math.pi / 2) * 180 / math.pi,
        lon: _wrapLon((minLon + maxLon) / 2),
      ),
      zoom: math.min(zoomX, zoomY).clamp(minZoom, maxZoom).toDouble(),
    );
  }

  static double _wrapLon(double lon) => ((lon + 180) % 360 + 360) % 360 - 180;

  /// Puntos de una curva suave entre dos ciudades, para que el arco se vea como
  /// un «salto» y no como una línea recta. Va por el lado corto, así que la
  /// longitud puede salirse de [-180, 180]: para dibujar, usar [arcSegments].
  static List<GeoPoint> arcPoints(
    GeoPoint from,
    GeoPoint to, {
    int segments = 32,
  }) {
    var toLon = to.lon;
    if (toLon - from.lon > 180) toLon -= 360;
    if (toLon - from.lon < -180) toLon += 360;

    final dLat = to.lat - from.lat;
    final dLon = toLon - from.lon;
    final length = math.sqrt(dLat * dLat + dLon * dLon);
    if (length == 0) return [from];

    // Punto de control desplazado hacia un lado, proporcional a la distancia.
    final bend = 0.2 * length;
    final controlLat = (from.lat + to.lat) / 2 + (dLon / length) * bend;
    final controlLon = (from.lon + toLon) / 2 - (dLat / length) * bend;

    return [
      for (var i = 0; i <= segments; i++)
        () {
          final t = i / segments;
          final u = 1 - t;
          return (
            lat: (u * u * from.lat + 2 * u * t * controlLat + t * t * to.lat)
                .clamp(-85.0, 85.0),
            lon: u * u * from.lon + 2 * u * t * controlLon + t * t * toLon,
          );
        }(),
    ];
  }

  static String _cityKey(EncounterRecord e) =>
      '${e.city?.trim().toLowerCase() ?? ''}|${e.countryCode ?? ''}';

  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_changes.cancel());
    super.dispose();
  }
}
