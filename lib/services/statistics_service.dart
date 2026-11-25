import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

class GlobalStatistics {
  const GlobalStatistics({
    required this.matches,
    required this.countries,
    required this.updatedAt,
  });

  final int matches;
  final int countries;
  final DateTime updatedAt;
}

class StatisticsService {
  StatisticsService({FirebaseDatabase? database})
    : _database = database ?? FirebaseDatabase.instance;

  final FirebaseDatabase _database;
  static const _hour = Duration.millisecondsPerHour;
  static final _countryCode = RegExp(r'^[A-Z]{2}$');

  Future<int> _serverNow() async {
    final event = await _database.ref('.info/serverTimeOffset').onValue.first;
    final offset = event.snapshot.value;
    return DateTime.now().millisecondsSinceEpoch +
        (offset is num ? offset.toInt() : 0);
  }

  int _hourStart(int time) => time - time % _hour;

  /// Cuenta el choque una sola vez, sin guardar las sesiones en los agregados.
  Future<void> recordMatch(
    String matchId,
    String scope,
    Set<String> countries,
  ) async {
    final hour = _hourStart(await _serverNow());
    try {
      await _recordForHour(matchId, scope, countries, hour);
    } on FirebaseException catch (error) {
      if (error.code != 'permission-denied') rethrow;
      final currentHour = _hourStart(await _serverNow());
      if (currentHour == hour) rethrow;
      // Si cambió la hora mientras se enviaba, Firebase rechazó el grupo anterior.
      await _recordForHour(matchId, scope, countries, currentHour);
    }
  }

  Future<void> _recordForHour(
    String matchId,
    String scope,
    Set<String> countries,
    int hour,
  ) {
    return _database.ref().update({
      'estadisticas/$hour/choques': ServerValue.increment(1),
      for (final country in countries.where(_countryCode.hasMatch))
        'estadisticas/$hour/paises/$country': true,
      'estadisticasControl/$hour': {'choque': matchId, 'alcance': scope},
      'estadisticasContadas/$matchId': hour.toString(),
    });
  }

  Future<GlobalStatistics> load() async {
    final now = await _serverNow();
    final currentHour = _hourStart(now);
    final firstHour = currentHour - 23 * _hour;
    final result = await _database
        .ref('estadisticas')
        .orderByKey()
        .startAt(firstHour.toString())
        .endAt(currentHour.toString())
        .get();

    var matches = 0;
    final countries = <String>{};
    for (final bucket in result.children) {
      final count = bucket.child('choques').value;
      if (count is num) matches += count.toInt();
      for (final country in bucket.child('paises').children) {
        final code = country.key;
        if (code != null && country.value == true) countries.add(code);
      }
    }
    return GlobalStatistics(
      matches: matches,
      countries: countries.length,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(now),
    );
  }
}
