import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:high_five/models/encounter_record.dart';
import 'package:high_five/repositories/encounter_repository.dart';
import 'package:high_five/services/local_database.dart';
import 'package:high_five/views/history_view.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// E10: la pantalla Bitácora con una base SQLite real en memoria (sin mocks).
void main() {
  sqfliteFfiInit();
  // En los tests no hay red: las fuentes caen a la del sistema.
  GoogleFonts.config.allowRuntimeFetching = false;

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

  Future<void> pumpHistory(WidgetTester tester) async {
    // La base es E/S real: la pantalla se monta y carga fuera del reloj falso del test.
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(home: HistoryView(repository: repository)),
      );
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump();
  }

  testWidgets('sin choques muestra el estado vacío', (tester) async {
    await pumpHistory(tester);
    expect(find.text('Aún no hay choques'), findsOneWidget);
  });

  testWidgets('muestra los choques guardados y el récord', (tester) async {
    await tester.runAsync(() async {
      await repository.save(
        EncounterRecord(
          matchId: 'a_b',
          happenedAt: DateTime.now(),
          deltaMs: 82,
          countryCode: 'JP',
          city: 'Tokio',
        ),
      );
    });

    await pumpHistory(tester);

    expect(find.text('Tokio'), findsOneWidget);
    expect(find.text('JP'), findsOneWidget);
    expect(find.text('HOY'), findsOneWidget);
    expect(find.text('82 ms'), findsNWidgets(2)); // tarjeta de récord + fila
    expect(find.text('récord'), findsOneWidget);
  });
}
