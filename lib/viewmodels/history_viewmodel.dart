import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/encounter_record.dart';
import '../repositories/encounter_repository.dart';

enum HistoryStatus { loading, ready, error }

/// Un día de la bitácora: «HOY», «AYER» o «18 NOV 2026».
class HistoryDay {
  const HistoryDay(this.title, this.encounters);

  final String title;
  final List<EncounterRecord> encounters;
}

/// E10-02 / E10-03: la bitácora local agrupada por día, con el récord personal.
class HistoryViewModel extends ChangeNotifier {
  HistoryViewModel({
    required EncounterRepository repository,
    DateTime Function()? clock,
  }) : _repository = repository,
       _clock = clock ?? DateTime.now {
    _changes = _repository.changes.listen((_) => unawaited(load()));
  }

  final EncounterRepository _repository;
  final DateTime Function() _clock;
  late final StreamSubscription<void> _changes;

  HistoryStatus status = HistoryStatus.loading;
  List<HistoryDay> days = const [];
  EncounterStats stats = EncounterStats.empty;
  String? errorMessage;

  bool get isEmpty => status == HistoryStatus.ready && days.isEmpty;

  Future<void> load() async {
    // Solo se muestra «cargando» la primera vez; al recargar se mantiene la lista.
    if (status == HistoryStatus.error) {
      status = HistoryStatus.loading;
      notifyListeners();
    }

    try {
      final encounters = await _repository.getAll();
      final newStats = await _repository.getStats();
      days = _groupByDay(encounters);
      stats = newStats;
      errorMessage = null;
      status = HistoryStatus.ready;
    } catch (error) {
      debugPrint('No se pudo leer la bitácora: $error');
      errorMessage = 'No pudimos leer tu bitácora.';
      status = HistoryStatus.error;
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> clear() async {
    try {
      await _repository.clear();
    } catch (error) {
      debugPrint('No se pudo borrar la bitácora: $error');
      errorMessage = 'No pudimos borrar tu bitácora.';
      notifyListeners();
    }
  }

  List<HistoryDay> _groupByDay(List<EncounterRecord> encounters) {
    final groups = <DateTime, List<EncounterRecord>>{};
    for (final encounter in encounters) {
      final t = encounter.happenedAt;
      groups.putIfAbsent(DateTime(t.year, t.month, t.day), () => []).add(
        encounter,
      );
    }
    // `getAll` ya viene del más reciente al más antiguo, y el mapa respeta ese orden.
    return [
      for (final entry in groups.entries)
        HistoryDay(dayTitle(entry.key, _clock()), entry.value),
    ];
  }

  static const _months = [
    'ENE', 'FEB', 'MAR', 'ABR', 'MAY', 'JUN',
    'JUL', 'AGO', 'SEP', 'OCT', 'NOV', 'DIC',
  ];

  static String dayTitle(DateTime day, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final date = DateTime(day.year, day.month, day.day);
    if (date == today) return 'HOY';
    if (date == DateTime(today.year, today.month, today.day - 1)) return 'AYER';
    return '${date.day} ${_months[date.month - 1]} ${date.year}';
  }

  static String formatTime(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  /// 15432.4 → «15.432 km»; 0.8 → «0,8 km».
  static String formatDistance(double km) {
    if (km < 10) return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
    final digits = km.round().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    return '$buffer km';
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    unawaited(_changes.cancel());
    super.dispose();
  }
}
