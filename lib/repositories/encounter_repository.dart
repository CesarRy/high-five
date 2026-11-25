import 'dart:async';

import 'package:sqflite/sqflite.dart';

import '../models/encounter_record.dart';
import '../services/local_database.dart';
import '../services/matchmaking_service.dart';

/// E10: la bitácora local. Todo vive en el teléfono; nada se sube a Firebase.
class EncounterRepository {
  EncounterRepository({LocalDatabase? database})
    : _database = database ?? LocalDatabase.instance;

  /// La que comparten el botón y la bitácora.
  static final EncounterRepository instance = EncounterRepository();

  final LocalDatabase _database;
  final _changes = StreamController<void>.broadcast();

  /// Avisa cuando la bitácora cambia, para que la pantalla se recargue sola.
  Stream<void> get changes => _changes.stream;

  /// E10-01: guarda un choque confirmado. Devuelve `false` si no se guardó
  /// (incompleto o ya registrado): nunca crea un registro falso ni duplicado.
  Future<bool> save(EncounterRecord record) async {
    if (!record.isValid) return false;

    final db = await _database.database;
    final id = await db.insert(
      'encounters',
      record.toRow()..remove('id'),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    final saved = id > 0;
    if (saved) _changes.add(null);
    return saved;
  }

  /// Atajo para el resultado de Firebase.
  /// [myCityGeo] es el centro de tu ciudad en ese momento (E11), nunca tu posición.
  Future<bool> saveMatch(
    MatchResult match, {
    DateTime? at,
    GeoPoint? myCityGeo,
  }) {
    return save(
      EncounterRecord(
        matchId: match.matchId,
        happenedAt: at ?? DateTime.now(),
        deltaMs: match.deltaMs,
        countryCode: match.partnerCountry,
        city: match.partnerCity,
        distanceKm: match.distanceKm,
        sharedInterests: match.sharedInterests,
        myCityGeo: myCityGeo,
      ),
    );
  }

  /// E11: guarda el centro de la ciudad de la otra persona, ya resuelto en el teléfono.
  Future<void> setPartnerCityGeo(String matchId, GeoPoint geo) async {
    final db = await _database.database;
    final rows = await db.update(
      'encounters',
      {'partner_lat': geo.lat, 'partner_lon': geo.lon},
      where: 'match_id = ?',
      whereArgs: [matchId],
    );
    if (rows > 0) _changes.add(null);
  }

  /// Marca que la foto del otro sí llegó a verse (la foto no se guarda).
  Future<void> markPhotoSeen(String matchId) async {
    final db = await _database.database;
    final rows = await db.update(
      'encounters',
      {'saw_photo': 1},
      where: 'match_id = ?',
      whereArgs: [matchId],
    );
    if (rows > 0) _changes.add(null);
  }

  /// E10-02: del más reciente al más antiguo.
  Future<List<EncounterRecord>> getAll() async {
    final db = await _database.database;
    final rows = await db.query(
      'encounters',
      orderBy: 'happened_at DESC, id DESC',
    );
    return rows.map(EncounterRecord.fromRow).toList();
  }

  /// E10-03: totales y récord, calculados solo de choques guardados (válidos).
  Future<EncounterStats> getStats() async {
    final db = await _database.database;
    final row = (await db.rawQuery('''
      SELECT COUNT(*)                     AS total,
             COUNT(DISTINCT country_code) AS countries,
             MIN(delta_ms)                AS best
      FROM encounters
    ''')).first;

    return EncounterStats(
      total: row['total'] as int? ?? 0,
      countries: row['countries'] as int? ?? 0,
      bestDeltaMs: row['best'] as int?,
    );
  }

  /// Borra toda la bitácora. El récord vuelve a quedar vacío.
  Future<void> clear() async {
    final db = await _database.database;
    await db.delete('encounters');
    _changes.add(null);
  }
}
