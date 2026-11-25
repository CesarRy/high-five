import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:high_five/models/encounter_record.dart';
import 'package:high_five/repositories/encounter_repository.dart';
import 'package:high_five/services/local_database.dart';
import 'package:high_five/views/map_view.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'map_fakes.dart';

/// Mosaicos en blanco: en los tests no hay red para pedirlos a OpenStreetMap.
class _BlankTiles extends TileProvider {
  static final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
  );

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(_png);
}

void main() {
  sqfliteFfiInit();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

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

  Future<void> pumpMap(WidgetTester tester, {VoidCallback? onOpenHistory}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // La base es E/S real: la pantalla se monta y carga fuera del reloj falso.
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: MapView(
            repository: repository,
            geocoder: FakeGeocoder({}),
            tileProvider: _BlankTiles(),
            onOpenHistory: onOpenHistory,
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump(); // pinta el mapa ya cargado
    await tester.pump(); // aplica el encuadre inicial de la cámara
  }

  testWidgets('E11-01/03 · sin choques: mapa con atribución y ranking vacío',
      (tester) async {
    await pumpMap(tester);

    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.text('OpenStreetMap'), findsOneWidget);
    expect(find.text('Aún no hay ciudades'), findsOneWidget);
  });

  testWidgets('E11-02/03/04 · pin ×N, ranking y resumen de la ciudad',
      (tester) async {
    await tester.runAsync(() async {
      for (final id in ['1', '2']) {
        await repository.save(
          EncounterRecord(
            matchId: id,
            happenedAt: DateTime(2026, 11, 20, 14, 32),
            deltaMs: 197,
            city: 'Tokio',
            countryCode: 'JP',
            myCityGeo: lima,
            partnerCityGeo: tokio,
          ),
        );
      }
    });

    var openedHistory = false;
    await pumpMap(tester, onOpenHistory: () => openedHistory = true);

    expect(find.text('JP ×2'), findsOneWidget); // pin del mapa
    expect(find.text('Tokio'), findsOneWidget); // fila del ranking
    expect(find.text('×2'), findsOneWidget);
    expect(find.byType(PolylineLayer<Object>), findsOneWidget);

    await tester.tap(find.text('Tokio'));
    await tester.pumpAndSettle();

    expect(find.text('2 encuentros'), findsOneWidget);
    expect(find.text('197 ms'), findsNWidgets(2));

    await tester.tap(find.text('Ver en la bitácora'));
    await tester.pumpAndSettle();
    expect(openedHistory, isTrue);
    expect(find.text('2 encuentros'), findsNothing); // el resumen se cerró
  });
}
