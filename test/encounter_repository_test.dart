import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:high_five/models/encounter_record.dart';
import 'package:high_five/repositories/encounter_repository.dart';
import 'package:high_five/services/local_database.dart';
import 'package:high_five/services/matchmaking_service.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

EncounterRecord _record(
  String matchId, {
  required DateTime at,
  int deltaMs = 100,
  String? country = 'PE',
  String? city = 'Lima',
}) => EncounterRecord(
  matchId: matchId,
  happenedAt: at,
  deltaMs: deltaMs,
  countryCode: country,
  city: city,
);

void main() {
  sqfliteFfiInit();

  late LocalDatabase database;
  late EncounterRepository repository;

  setUp(() {
    database = LocalDatabase(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
    repository = EncounterRepository(database: database);
  });

  tearDown(() => database.close());

  group('E10-01 · registrar encuentro', () {
    test('guarda un choque confirmado con sus datos permitidos', () async {
      final at = DateTime(2026, 11, 21, 14, 32);
      final saved = await repository.saveMatch(
        const MatchResult(
          matchId: 'a_b',
          partnerUid: 'uid-que-no-se-guarda',
          deltaMs: 197,
          scopeKey: 'world',
          partnerCountry: 'JP',
          partnerCity: 'Tokio',
          sharedInterests: ['Música', 'Cine'],
          distanceKm: 15432.4,
        ),
        at: at,
      );

      expect(saved, isTrue);
      final [record] = await repository.getAll();
      expect(record.matchId, 'a_b');
      expect(record.happenedAt, at);
      expect(record.deltaMs, 197);
      expect(record.countryCode, 'JP');
      expect(record.city, 'Tokio');
      expect(record.sawPhoto, isFalse);
      // E6: solo los intereses en común y la distancia ya calculada.
      expect(record.sharedInterests, ['Música', 'Cine']);
      expect(record.distanceKm, 15432.4);
    });

    test('no guarda la identidad de la otra persona', () async {
      await repository.saveMatch(
        const MatchResult(
          matchId: 'a_b',
          partnerUid: 'secreto',
          deltaMs: 1,
          scopeKey: 'world',
        ),
      );
      final db = await database.database;
      final rows = await db.query('encounters');
      expect(rows.single.values, isNot(contains('secreto')));
    });

    test('un choque incompleto no produce un registro falso', () async {
      final now = DateTime.now();
      expect(await repository.save(_record('', at: now)), isFalse);
      expect(await repository.save(_record('x', at: now, deltaMs: -5)), isFalse);
      expect(await repository.getAll(), isEmpty);
    });

    test('el mismo encuentro no se guarda dos veces', () async {
      final now = DateTime.now();
      expect(await repository.save(_record('a_b', at: now)), isTrue);
      expect(await repository.save(_record('a_b', at: now)), isFalse);
      expect(await repository.getAll(), hasLength(1));
    });

    test('marca que la foto se vio, sin guardar la foto', () async {
      await repository.save(_record('a_b', at: DateTime.now()));
      await repository.markPhotoSeen('a_b');
      expect((await repository.getAll()).single.sawPhoto, isTrue);
    });

    test('avisa cuando la bitácora cambia', () async {
      final changes = expectLater(repository.changes, emits(null));
      await repository.save(_record('a_b', at: DateTime.now()));
      await changes;
    });
  });

  group('E10-02 · ver bitácora', () {
    test('ordena del más reciente al más antiguo', () async {
      await repository.save(_record('viejo', at: DateTime(2026, 11, 1)));
      await repository.save(_record('nuevo', at: DateTime(2026, 11, 20)));
      await repository.save(_record('medio', at: DateTime(2026, 11, 10)));

      final ids = (await repository.getAll()).map((r) => r.matchId);
      expect(ids, ['nuevo', 'medio', 'viejo']);
    });
  });

  group('E10-03 · récord personal', () {
    test('sin choques no hay récord', () async {
      final stats = await repository.getStats();
      expect(stats.total, 0);
      expect(stats.countries, 0);
      expect(stats.bestDeltaMs, isNull);
    });

    test('el récord es la menor diferencia y se actualiza con uno mejor',
        () async {
      final now = DateTime.now();
      await repository.save(_record('a', at: now, deltaMs: 300));
      await repository.save(_record('b', at: now, deltaMs: 120, country: 'JP'));
      expect((await repository.getStats()).bestDeltaMs, 120);

      await repository.save(_record('c', at: now, deltaMs: 45, country: 'JP'));
      final stats = await repository.getStats();
      expect(stats.bestDeltaMs, 45);
      expect(stats.total, 3);
      expect(stats.countries, 2);
    });

    test('al borrar la bitácora el récord vuelve a vacío', () async {
      await repository.save(_record('a', at: DateTime.now(), deltaMs: 80));
      await repository.clear();
      expect(await repository.getAll(), isEmpty);
      expect((await repository.getStats()).bestDeltaMs, isNull);
    });
  });

  group('E10-04 · sin fotos', () {
    test('el esquema no tiene columnas de foto, imagen ni ruta', () async {
      final db = await database.database;
      final columns = (await db.rawQuery('PRAGMA table_info(encounters)'))
          .map((c) => (c['name']! as String).toLowerCase());

      for (final column in columns) {
        expect(
          column,
          isNot(matches(RegExp(r'image|imagen|path|ruta|blob|jpg|base64'))),
        );
      }
      // `saw_photo` es solo un sí/no; no hay ninguna columna BLOB.
      final types = (await db.rawQuery('PRAGMA table_info(encounters)'))
          .map((c) => (c['type']! as String).toUpperCase());
      expect(types, isNot(contains('BLOB')));
    });
  });

  group('E10-05 · versiones y migraciones', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('high_five_db_test');
    });

    tearDown(() => dir.delete(recursive: true));

    test('reabrir la base conserva los choques guardados', () async {
      final file = p.join(dir.path, 'high_five.db');

      final first = LocalDatabase(factory: databaseFactoryFfiNoIsolate, path: file);
      await EncounterRepository(database: first)
          .save(_record('a_b', at: DateTime(2026, 11, 21), deltaMs: 99));
      await first.close();

      final second = LocalDatabase(factory: databaseFactoryFfiNoIsolate, path: file);
      final records = await EncounterRepository(database: second).getAll();
      expect(records.single.deltaMs, 99);
      expect(await (await second.database).getVersion(), LocalDatabase.version);
      await second.close();
    });

    test('hay una migración para cada versión del esquema', () {
      for (var v = 1; v <= LocalDatabase.version; v++) {
        expect(LocalDatabase.migrations, contains(v));
      }
    });

    test('si falta una migración, falla con un mensaje claro', () async {
      final db = await databaseFactoryFfiNoIsolate.openDatabase(
        inMemoryDatabasePath,
      );
      await expectLater(
        LocalDatabase.migrate(db, LocalDatabase.version, LocalDatabase.version + 1),
        throwsA(isA<StateError>()),
      );
      await db.close();
    });
  });
}
