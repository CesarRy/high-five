import 'dart:convert';

/// Un punto del mapa. En la bitácora solo se guardan **centros de ciudad**,
/// nunca la posición exacta de nadie.
typedef GeoPoint = ({double lat, double lon});

/// E10: lo que la bitácora guarda de un choque, en el teléfono.
///
/// Solo datos permitidos: hora, ciudad/país ya reducidos, diferencia en ms,
/// distancia aproximada e intereses comunes. **Nunca** la foto ni una ruta
/// a ella (E10-04), ni el identificador de la otra persona.
class EncounterRecord {
  const EncounterRecord({
    this.id,
    required this.matchId,
    required this.happenedAt,
    required this.deltaMs,
    this.countryCode,
    this.city,
    this.distanceKm,
    this.sharedInterests = const [],
    this.sawPhoto = false,
    this.myCityGeo,
    this.partnerCityGeo,
  });

  /// Clave local de SQLite. `null` antes de guardarse.
  final int? id;

  /// Identificador del encuentro (no de la persona). Evita guardar el mismo choque dos veces.
  final String matchId;

  final DateTime happenedAt;
  final int deltaMs;

  /// Código del país de la otra persona, por ejemplo `JP`.
  final String? countryCode;

  /// Ciudad de la otra persona, por ejemplo «Tokio».
  final String? city;

  /// E6-05: distancia aproximada. `null` mientras no se pueda calcular.
  final double? distanceKm;

  /// E6-02: intereses en común revelados después del choque.
  final List<String> sharedInterests;

  /// Si llegó a verse la foto de la otra persona (la foto en sí no se guarda).
  final bool sawPhoto;

  /// E11-02: centro de **tu** ciudad cuando chocaste (de donde sale el arco).
  final GeoPoint? myCityGeo;

  /// E11-02: centro de la ciudad de la otra persona (donde termina el arco).
  final GeoPoint? partnerCityGeo;

  /// Un choque es válido si Firebase lo confirmó con un id y un tiempo con sentido.
  bool get isValid => matchId.isNotEmpty && deltaMs >= 0;

  Map<String, Object?> toRow() => {
    'id': ?id,
    'match_id': matchId,
    'happened_at': happenedAt.millisecondsSinceEpoch,
    'delta_ms': deltaMs,
    'country_code': countryCode,
    'city': city,
    'distance_km': distanceKm,
    'shared_interests': jsonEncode(sharedInterests),
    'saw_photo': sawPhoto ? 1 : 0,
    'my_lat': myCityGeo?.lat,
    'my_lon': myCityGeo?.lon,
    'partner_lat': partnerCityGeo?.lat,
    'partner_lon': partnerCityGeo?.lon,
  };

  factory EncounterRecord.fromRow(Map<String, Object?> row) {
    final interests = row['shared_interests'];
    return EncounterRecord(
      id: row['id'] as int?,
      matchId: row['match_id']! as String,
      happenedAt: DateTime.fromMillisecondsSinceEpoch(
        row['happened_at']! as int,
      ),
      deltaMs: row['delta_ms']! as int,
      countryCode: row['country_code'] as String?,
      city: row['city'] as String?,
      distanceKm: (row['distance_km'] as num?)?.toDouble(),
      sharedInterests: interests is String
          ? List<String>.from(jsonDecode(interests) as List)
          : const [],
      sawPhoto: row['saw_photo'] == 1,
      myCityGeo: _geo(row['my_lat'], row['my_lon']),
      partnerCityGeo: _geo(row['partner_lat'], row['partner_lon']),
    );
  }

  static GeoPoint? _geo(Object? lat, Object? lon) => lat is num && lon is num
      ? (lat: lat.toDouble(), lon: lon.toDouble())
      : null;
}

/// Los números de arriba de la bitácora.
class EncounterStats {
  const EncounterStats({
    required this.total,
    required this.countries,
    this.bestDeltaMs,
  });

  static const empty = EncounterStats(total: 0, countries: 0);

  final int total;
  final int countries;

  /// E10-03: el récord personal. `null` si no hay choques.
  final int? bestDeltaMs;
}
