import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:high_five/models/encounter_record.dart';
import 'package:high_five/repositories/encounter_repository.dart';
import 'package:high_five/services/local_database.dart';
import 'package:high_five/services/matchmaking_service.dart';
import 'package:high_five/viewmodels/map_viewmodel.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'map_fakes.dart';

EncounterRecord _record(
  String id, {
  String? city = 'Tokio',
  String? country = 'JP',
  DateTime? at,
  GeoPoint? mine = lima,
  GeoPoint? theirs = tokio,
}) => EncounterRecord(
  matchId: id,
  happenedAt: at ?? DateTime(2026, 11, 20),
  deltaMs: 100,
  city: city,
  countryCode: country,
  myCityGeo: mine,
  partnerCityGeo: theirs,
);

void main() {
  sqfliteFfiInit();

  group('E10-05 · migración de la versión 1 a la 2', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('high_five_migration');
    });

    tearDown(() => dir.delete(recursive: true));

    test('los choques de la versión 1 se conservan y ganan columnas de mapa',
        () async {
      final file = p.join(dir.path, 'high_five.db');

      // Un teléfono con la app de E10 (esquema 1) y un choque guardado.
      final v1 = await databaseFactoryFfiNoIsolate.openDatabase(
        file,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) => LocalDatabase.migrate(db, 0, 1),
        ),
      );
      await v1.insert('encounters', {
        'match_id': 'viejo',
        'happened_at': DateTime(2026, 11, 1).millisecondsSinceEpoch,
        'delta_ms': 82,
        'country_code': 'JP',
        'city': 'Tokio',
      });
      await v1.close();

      // Se actualiza la app: la base se abre con la versión actual.
      final database = LocalDatabase(
        factory: databaseFactoryFfiNoIsolate,
        path: file,
      );
      final repository = EncounterRepository(database: database);

      final [old] = await repository.getAll();
      expect(old.matchId, 'viejo');
      expect(old.deltaMs, 82);
      expect(old.myCityGeo, isNull);
      expect(old.partnerCityGeo, isNull);
      expect(await (await database.database).getVersion(), 2);

      await repository.setPartnerCityGeo('viejo', tokio);
      expect((await repository.getAll()).single.partnerCityGeo, tokio);
      await database.close();
    });
  });

  group('con base en memoria', () {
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

    test('al chocar se guarda el centro de tu ciudad, no tu posición', () async {
      await repository.saveMatch(
        const MatchResult(
          matchId: 'a_b',
          partnerUid: 'x',
          deltaMs: 10,
          scopeKey: 'world',
          partnerCity: 'Tokio',
          partnerCountry: 'JP',
        ),
        myCityGeo: lima,
      );
      final [record] = await repository.getAll();
      expect(record.myCityGeo, lima);
      expect(record.partnerCityGeo, isNull); // se resuelve al abrir el mapa
    });

    test('E11-02 · ubica las ciudades que faltan una sola vez', () async {
      await repository.save(_record('1', theirs: null));
      await repository.save(_record('2', theirs: null, at: DateTime(2026, 11, 21)));
      await repository.save(_record('3', city: null, country: null, theirs: null));

      final geocoder = FakeGeocoder({'Tokio, JP': tokio});
      final vm = MapViewModel(repository: repository, geocoder: geocoder);
      await vm.load();
      await pumpEventQueue();

      // Dos choques en Tokio → una sola consulta (caché); sin ciudad → ninguna.
      expect(geocoder.asked, ['Tokio, JP']);
      final records = await repository.getAll();
      expect(records.where((r) => r.partnerCityGeo == tokio), hasLength(2));
      expect(vm.pins.single.label, 'Tokio');
      expect(vm.pins.single.count, 2);

      // Recargar no vuelve a preguntar.
      await vm.load();
      await pumpEventQueue();
      expect(geocoder.asked, hasLength(1));
      vm.dispose();
    });

    test('sin red o ciudad desconocida: sale en el ranking pero sin pin',
        () async {
      await repository.save(_record('1', city: 'Atlántida', country: 'XX', theirs: null));
      final vm = MapViewModel(repository: repository, geocoder: FakeGeocoder({}));
      await vm.load();
      await pumpEventQueue();

      expect(vm.ranking.single.label, 'Atlántida');
      expect(vm.pins, isEmpty);
      expect(vm.arcs, isEmpty);
      vm.dispose();
    });

    test('E11-03 · sin choques el ranking queda vacío', () async {
      final vm = MapViewModel(repository: repository, geocoder: FakeGeocoder({}));
      await vm.load();
      expect(vm.isEmpty, isTrue);
      vm.dispose();
    });
  });

  group('E11-03 · ranking por ciudad', () {
    test('ordena por cantidad y desempata por el más reciente', () {
      final ranking = MapViewModel.buildRanking([
        _record('1', city: 'Tokio', country: 'JP', at: DateTime(2026, 11, 1)),
        _record('2', city: 'Cusco', country: 'PE', at: DateTime(2026, 11, 2), theirs: cusco),
        _record('3', city: 'Tokio', country: 'JP', at: DateTime(2026, 11, 3)),
        _record('4', city: 'Lima', country: 'PE', at: DateTime(2026, 11, 4), theirs: lima),
        _record('5', city: null, country: null, theirs: null),
      ]);

      expect(ranking.map((c) => c.label), [
        'Tokio', // ×2
        'Lima', // ×1, el más reciente
        'Cusco',
        'Ciudad desconocida', // siempre al final, aunque sea más reciente
      ]);
      expect(ranking.first.count, 2);
      // Dentro de la ciudad, del más reciente al más antiguo.
      expect(ranking.first.encounters.map((e) => e.matchId), ['3', '1']);
      // El total coincide con la bitácora.
      expect(ranking.fold<int>(0, (sum, c) => sum + c.count), 5);
    });

    test('la misma ciudad escrita con otra mayúscula cuenta junta', () {
      final ranking = MapViewModel.buildRanking([
        _record('1', city: 'Tokio'),
        _record('2', city: 'tokio '),
      ]);
      expect(ranking.single.count, 2);
    });
  });

  group('E11-02 · arcos', () {
    test('un arco por par de ciudades, con cuántas veces se repite', () {
      final arcs = MapViewModel.buildArcs([
        _record('1'),
        _record('2'),
        _record('3', city: 'Cusco', country: 'PE', theirs: cusco),
      ]);
      expect(arcs, hasLength(2));
      expect(arcs.firstWhere((a) => a.to == tokio).count, 2);
    });

    test('sin tu ciudad o sin la suya no se inventa un arco', () {
      final arcs = MapViewModel.buildArcs([
        _record('1', mine: null),
        _record('2', theirs: null),
      ]);
      expect(arcs, isEmpty);
    });

    test('la curva empieza y termina en los centros de ciudad', () {
      final points = MapViewModel.arcPoints(lima, cusco);
      expect(points.first.lat, closeTo(lima.lat, 1e-9));
      expect(points.first.lon, closeTo(lima.lon, 1e-9));
      expect(points.last.lat, closeTo(cusco.lat, 1e-9));
      expect(points.last.lon, closeTo(cusco.lon, 1e-9));
    });

    test('cruza el Pacífico por el lado corto', () {
      // Lima → Tokio: por el Pacífico la diferencia de longitud es < 180°.
      final points = MapViewModel.arcPoints(lima, tokio);
      for (var i = 1; i < points.length; i++) {
        expect((points[i].lon - points[i - 1].lon).abs(), lessThan(20));
      }
      expect(points.last.lon, closeTo(tokio.lon - 360, 1e-9));
    });

    test('el encuadre de Lima y Tokio se centra en el Pacífico', () {
      const phone = (width: 390.0, height: 430.0);
      final camera = MapViewModel.cameraFor([lima, tokio], phone);
      // Entre Tokio (139,6°) y Lima (-77°) por el Pacífico: ~-148,7°.
      expect(camera.center.lon, closeTo(-148.7, 0.5));
      expect(camera.zoom, inInclusiveRange(1, 6));

      // Lima y Cusco: centro entre las dos, sin cruzar el Pacífico, y más cerca.
      final near = MapViewModel.cameraFor([lima, cusco], phone);
      expect(near.center.lon, closeTo((lima.lon + cusco.lon) / 2, 0.01));
      expect(near.zoom, greaterThan(camera.zoom));

      // Una sola ciudad: centrada en ella.
      expect(MapViewModel.cameraFor([cusco], phone).center, cusco);
    });

    test('para dibujar, el arco se parte en el borde del mapa', () {
      final segments = MapViewModel.arcSegments(lima, tokio);
      expect(segments, hasLength(2));
      for (final point in segments.expand((s) => s)) {
        expect(point.lon, inInclusiveRange(-180, 180));
      }
      expect(segments.first.last.lon, -180);
      expect(segments.last.first.lon, 180);
      expect(segments.first.last.lat, segments.last.first.lat);
      expect(segments.last.last.lon, closeTo(tokio.lon, 1e-9));

      // Sin cruzar el antimeridiano queda en un solo tramo.
      expect(MapViewModel.arcSegments(lima, cusco), hasLength(1));
    });
  });
}
