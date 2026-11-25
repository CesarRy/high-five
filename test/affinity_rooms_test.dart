import 'package:flutter_test/flutter_test.dart';
import 'package:high_five/models/interest.dart';
import 'package:high_five/models/location_precision.dart';
import 'package:high_five/models/scope_option.dart';
import 'package:high_five/repositories/user_preferences_repository.dart';
import 'package:high_five/services/affinity.dart';
import 'package:high_five/services/location_service.dart';
import 'package:high_five/services/matchmaking_service.dart';
import 'package:high_five/services/preferences_service.dart';
import 'package:high_five/services/room_service.dart';
import 'package:high_five/viewmodels/profile_viewmodel.dart';

/// Preferencias en memoria para no depender del almacenamiento del teléfono.
class _FakePreferences implements PreferencesService {
  final values = <String, Object?>{};

  @override
  Future<List<String>> loadInterestValues() async =>
      (values['interests'] as List<String>?) ?? const [];
  @override
  Future<void> saveInterestValues(List<String> v) async => values['interests'] = v;
  @override
  Future<String?> loadPrecisionValue() async => values['precision'] as String?;
  @override
  Future<void> savePrecisionValue(String v) async => values['precision'] = v;
  @override
  Future<String?> loadRoomValue() async => values['room'] as String?;
  @override
  Future<void> saveRoomValue(String? v) async => values['room'] = v;
  @override
  Future<String?> loadScopeValue() async => values['scope'] as String?;
  @override
  Future<void> saveScopeValue(String v) async => values['scope'] = v;
  @override
  Future<String?> loadInstagramValue() async => values['instagram'] as String?;
  @override
  Future<void> saveInstagramValue(String? v) async => values['instagram'] = v;
}

void main() {
  group('E6 · afinidad', () {
    test('solo devuelve los intereses en común', () {
      expect(
        Affinity.shared(['musica', 'cine', 'arte'], ['arte', 'comida', 'musica']),
        ['musica', 'arte'],
      );
      expect(Affinity.shared([], ['arte']), isEmpty);
    });

    test('prioriza más intereses compartidos y, si empatan, menor diferencia', () {
      final candidatas = [
        (id: 'rapida_sin_afinidad', shared: 0, delta: 50),
        (id: 'lenta_con_afinidad', shared: 2, delta: 900),
        (id: 'media_con_afinidad', shared: 2, delta: 300),
      ]..sort(
          (a, b) => Affinity.compareCandidates(
            sharedA: a.shared,
            deltaA: a.delta,
            sharedB: b.shared,
            deltaB: b.delta,
          ),
        );
      expect(candidatas.map((c) => c.id), [
        'media_con_afinidad',
        'lenta_con_afinidad',
        'rapida_sin_afinidad',
      ]);
    });
  });

  group('E6 · distancia', () {
    test('Lima–Cusco ronda los 580 km', () {
      final km = Affinity.distanceKm(-12.0464, -77.0428, -13.5320, -71.9675);
      expect(km, closeTo(575, 15));
    });

    test('usa 500 m solo si ambas personas lo eligieron', () {
      final ciudad = {'lat': -12.0464, 'lon': -77.0428};
      final a = {'cityGeo': ciudad, 'fineGeo': {'lat': -12.1, 'lon': -77.0}};
      final soloCiudad = {'cityGeo': ciudad};
      final b = {'cityGeo': ciudad, 'fineGeo': {'lat': -12.2, 'lon': -77.0}};

      expect(Affinity.distanceBetween(a, soloCiudad)!.fine, isFalse);
      expect(Affinity.distanceBetween(a, b)!.fine, isTrue);
      expect(Affinity.distanceBetween(a, b)!.km, closeTo(11.1, 0.5));
      expect(Affinity.distanceBetween({}, soloCiudad), isNull);
    });

    test('formato legible', () {
      expect(Affinity.formatDistance(3, fine: false), 'en tu ciudad');
      expect(Affinity.formatDistance(0.4, fine: true), '< 1 km');
      expect(Affinity.formatDistance(2.35, fine: true), '2,4 km');
      expect(Affinity.formatDistance(10432, fine: false), '10 432 km');
    });

    test('el cuadro de 500 m esconde el punto exacto', () {
      final cuadro = LocationService.centroDeCuadro(-12.08483, -76.97112, 0.005);
      expect(cuadro.lat, isNot(-12.08483));
      // Dos puntos a ~100 m caen en el mismo cuadro.
      expect(LocationService.centroDeCuadro(-12.0849, -76.9712, 0.005), cuadro);
      expect((cuadro.lat - -12.08483).abs(), lessThan(0.005));
    });
  });

  group('E6 · perfil invisible', () {
    test('máximo cinco intereses, se guardan y se pueden quitar', () async {
      final prefs = _FakePreferences();
      final vm = ProfileViewModel(UserPreferencesRepository(prefs));
      await vm.load();

      for (final interest in Interest.values.take(6)) {
        await vm.toggle(interest);
      }
      expect(vm.interests.length, Interest.max);
      expect(vm.errorMessage, isNotNull);
      expect(prefs.values['interests'], hasLength(5));

      await vm.toggle(Interest.musica);
      expect(vm.isSelected(Interest.musica), isFalse);
      expect(prefs.values['interests'], hasLength(4));
    });

    test('la precisión por defecto es la ciudad y es reversible', () async {
      final prefs = _FakePreferences();
      final vm = ProfileViewModel(UserPreferencesRepository(prefs));
      await vm.load();
      expect(vm.precision, LocationPrecision.city);

      await vm.setPrecision(LocationPrecision.fine);
      expect(prefs.values['precision'], 'fine');
      await vm.setPrecision(LocationPrecision.city);
      expect(prefs.values['precision'], 'city');
    });
  });

  group('E7 · salas', () {
    test('valida códigos de cuatro letras', () {
      expect(RoomService.normalize('abcd'), 'ABCD');
      expect(RoomService.normalize(' ab cd '), 'ABCD');
      expect(RoomService.normalize('ABC'), isNull);
      expect(RoomService.normalize('AB1D'), isNull);
      expect(RoomService.normalize('ABCDE'), isNull);
    });

    test('la sala manda sobre el alcance: nunca se cruza a otra cola', () {
      expect(
        MatchmakingService.scopeKey(scope: ScopeOption.world, room: 'ABCD'),
        'room_ABCD',
      );
      expect(
        MatchmakingService.scopeKey(
          scope: ScopeOption.country,
          countryCode: 'PE',
          room: 'WXYZ',
        ),
        'room_WXYZ',
      );
      expect(MatchmakingService.scopeKey(scope: ScopeOption.world), 'world');
    });
  });
}
