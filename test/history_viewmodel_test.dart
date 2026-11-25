import 'package:flutter_test/flutter_test.dart';
import 'package:high_five/models/encounter_record.dart';
import 'package:high_five/repositories/encounter_repository.dart';
import 'package:high_five/services/local_database.dart';
import 'package:high_five/viewmodels/history_viewmodel.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Una base que no abre, para probar el estado de error.
class _BrokenDatabase extends LocalDatabase {
  _BrokenDatabase() : super(factory: databaseFactoryFfiNoIsolate);

  @override
  Future<Database> get database => Future.error(StateError('disco lleno'));
}

void main() {
  sqfliteFfiInit();

  final now = DateTime(2026, 11, 21, 18, 0);

  group('títulos de día', () {
    test('hoy, ayer y fechas anteriores', () {
      expect(HistoryViewModel.dayTitle(DateTime(2026, 11, 21, 9), now), 'HOY');
      expect(HistoryViewModel.dayTitle(DateTime(2026, 11, 20, 23), now), 'AYER');
      expect(
        HistoryViewModel.dayTitle(DateTime(2026, 11, 3), now),
        '3 NOV 2026',
      );
      // Cambio de mes.
      expect(
        HistoryViewModel.dayTitle(DateTime(2026, 11, 30), DateTime(2026, 12, 1)),
        'AYER',
      );
    });
  });

  test('formatos de hora y distancia', () {
    expect(HistoryViewModel.formatTime(DateTime(2026, 1, 1, 9, 5)), '09:05');
    expect(HistoryViewModel.formatDistance(15432.4), '15.432 km');
    expect(HistoryViewModel.formatDistance(765), '765 km');
    expect(HistoryViewModel.formatDistance(0.8), '0,8 km');
  });

  group('carga', () {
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

    test('sin choques queda vacía (no en error)', () async {
      final vm = HistoryViewModel(repository: repository, clock: () => now);
      expect(vm.status, HistoryStatus.loading);
      await vm.load();
      expect(vm.status, HistoryStatus.ready);
      expect(vm.isEmpty, isTrue);
      vm.dispose();
    });

    test('agrupa por día, del más reciente al más antiguo', () async {
      for (final (id, at) in [
        ('hoy-1', DateTime(2026, 11, 21, 14, 32)),
        ('ayer', DateTime(2026, 11, 20, 20, 15)),
        ('hoy-2', DateTime(2026, 11, 21, 11, 8)),
      ]) {
        await repository.save(
          EncounterRecord(matchId: id, happenedAt: at, deltaMs: 100),
        );
      }

      final vm = HistoryViewModel(repository: repository, clock: () => now);
      await vm.load();

      expect(vm.days.map((d) => d.title), ['HOY', 'AYER']);
      expect(vm.days.first.encounters.map((e) => e.matchId), ['hoy-1', 'hoy-2']);
      expect(vm.stats.total, 3);
      vm.dispose();
    });

    test('se recarga sola cuando entra un choque nuevo', () async {
      final vm = HistoryViewModel(repository: repository, clock: () => now);
      await vm.load();
      expect(vm.isEmpty, isTrue);

      await repository.save(
        EncounterRecord(matchId: 'nuevo', happenedAt: now, deltaMs: 50),
      );
      await pumpEventQueue();

      expect(vm.stats.total, 1);
      expect(vm.stats.bestDeltaMs, 50);
      vm.dispose();
    });

    test('si la base falla, muestra error en vez de datos falsos', () async {
      final vm = HistoryViewModel(
        repository: EncounterRepository(database: _BrokenDatabase()),
        clock: () => now,
      );
      await vm.load();
      expect(vm.status, HistoryStatus.error);
      expect(vm.errorMessage, isNotNull);
      expect(vm.days, isEmpty);
      vm.dispose();
    });
  });
}
