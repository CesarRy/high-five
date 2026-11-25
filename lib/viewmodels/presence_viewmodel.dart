import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/location_precision.dart';
import '../models/scope_option.dart';
import '../repositories/encounter_repository.dart';
import '../repositories/user_preferences_repository.dart';
import '../services/location_service.dart';
import '../services/matchmaking_service.dart';
import '../services/presence_service.dart';

class PresenceViewModel extends ChangeNotifier {
  PresenceViewModel({
    required PresenceService service,
    required MatchmakingService matchmakingService,
    required ScopeOption initialScope,
    LocationService? locationService,
    UserPreferencesRepository? preferences,
    EncounterRepository? encounters,
  })  : _service = service,
        _matchmakingService = matchmakingService,
        _locationService = locationService ?? LocationService(),
        _preferences = preferences,
        _encounters = encounters,
        _scope = initialScope {
    _watchConnection();
    _watchCount();
    unawaited(_ubicar());
  }

  final PresenceService _service;
  final MatchmakingService _matchmakingService;
  final LocationService _locationService;
  final UserPreferencesRepository? _preferences;

  /// E10: donde se anota cada choque. `null` = no se guarda (por ejemplo, en tests).
  final EncounterRepository? _encounters;

  /// E5: tu país, ciudad y celda. `null` mientras el GPS responde.
  MiUbicacion? ubicacion;

  Future<void> _ubicar() async {
    ubicacion = await _locationService.obtener();
    _watchCount(); // «Mi país» y «Cerca» dependen de la ubicación
    notifyListeners();
  }

  ScopeOption _scope;
  ScopeOption get scope => _scope;

  /// E7: la sala vigente. Mientras haya una, manda sobre el alcance.
  String? _room;
  String? get room => _room;

  bool isSearching = false;
  bool isStarting = false;
  bool isConnected = false;
  int availableCount = 0;
  String? errorMessage;
  MatchResult? matchResult;

  StreamSubscription<bool>? _connectionSubscription;
  StreamSubscription<int>? _countSubscription;
  StreamSubscription<MatchResult?>? _matchSubscription;
  Timer? _windowTimer;

  String? get _countryCode =>
      _scope == ScopeOption.country ? ubicacion?.pais : null;

  String? get _cell =>
      _scope == ScopeOption.nearby ? ubicacion?.celda : null;

  void _watchConnection() {
    _connectionSubscription = _service.watchConnection().listen(
          (connected) {
        isConnected = connected;
        notifyListeners();
      },
      onError: (_) {
        isConnected = false;
        notifyListeners();
      },
    );
  }

  void _watchCount() {
    _countSubscription?.cancel();
    _countSubscription = _service
        .watchAvailableCount(
      scope: _scope,
      countryCode: _countryCode,
      cell: _cell,
      room: _room,
    )
        .listen(
          (count) {
        availableCount = count;
        notifyListeners();
      },
      onError: (_) {
        errorMessage = 'No se pudo actualizar el contador.';
        notifyListeners();
      },
    );
  }

  void _watchMyMatch() {
    _matchSubscription?.cancel();
    _matchSubscription = _matchmakingService
        .watchMyMatch(
      scope: _scope,
      countryCode: _countryCode,
      cell: _cell,
      room: _room,
    )
        .listen(
          (result) {
        if (result == null || matchResult != null) return;

        _windowTimer?.cancel();
        matchResult = result;
        isSearching = false;
        isStarting = false;

        // Al emparejarse, deja de aparecer en el contador de presencia.
        unawaited(_service.stopSearching());
        unawaited(_registrarEncuentro(result));
        notifyListeners();
      },
      onError: (_) {
        errorMessage = 'No se pudo recibir el resultado del encuentro.';
        notifyListeners();
      },
    );
  }

  /// E10-01: el choque ya está confirmado por Firebase, así que se anota en la
  /// bitácora en el momento (aunque luego se cierre la app durante el instante).
  /// Si la base local falla, el botón sigue funcionando (E10-05).
  Future<void> _registrarEncuentro(MatchResult result) async {
    try {
      // E11: el centro de tu ciudad (no tu posición) para el arco del mapa.
      await _encounters?.saveMatch(result, myCityGeo: ubicacion?.centroCiudad);
    } catch (error) {
      debugPrint('No se pudo guardar el encuentro en la bitácora: $error');
    }
  }

  Future<void> startSearching() async {
    if (isSearching || isStarting || matchResult != null) return;

    isStarting = true;
    errorMessage = null;
    matchResult = null;
    notifyListeners();

    try {
      await _matchmakingService.checkBlock();
      _watchMyMatch();
      await _service.startSearching(
        scope: _scope,
        countryCode: _countryCode,
        cell: _cell,
        room: _room,
      );

      await _matchmakingService.requestMatch(
        scope: _scope,
        countryCode: _countryCode,
        cell: _cell,
        room: _room,
        profile: await _matchProfile(),
      );

      if (matchResult == null) {
        isSearching = true;

        _windowTimer = Timer(const Duration(seconds: 15), () async {
          if (!isSearching || matchResult != null) return;

          await stopSearching();
          errorMessage = 'No hubo un encuentro en esta ventana. Inténtalo de nuevo.';
          notifyListeners();
        });
      }
    } catch (error, stackTrace) {
      await _matchSubscription?.cancel();
      debugPrint('Error al iniciar la búsqueda: $error');
      debugPrintStack(stackTrace: stackTrace);

      try {
        await _matchmakingService.cancelRequest();
      } catch (cleanupError) {
        debugPrint('Error al limpiar la solicitud: $cleanupError');
      }

      try {
        await _service.stopSearching();
      } catch (cleanupError) {
        debugPrint('Error al limpiar la presencia: $cleanupError');
      }

      if (error is MatchmakingBlocked) {
        errorMessage = 'Búsqueda bloqueada temporalmente. '
            'Podrás volver a buscar en ${error.remainingMinutes} min.';
      } else {
        errorMessage = 'No se pudo iniciar la búsqueda. Inténtalo de nuevo.';
      }
    } finally {
      isStarting = false;
      notifyListeners();
    }
  }

  Future<void> stopSearching() async {
    _windowTimer?.cancel();
    isSearching = false;
    isStarting = false;
    notifyListeners();

    try {
      await _matchmakingService.cancelRequest();
      await _service.stopSearching();
      errorMessage = null;
    } catch (_) {
      errorMessage = 'No se pudo cancelar la búsqueda.';
    }

    notifyListeners();
  }

  /// E6: intereses y precisión se leen en cada búsqueda, así los cambios del perfil
  /// se aplican sin reiniciar. Si algo falla, se busca sin ellos.
  Future<MatchProfile> _matchProfile() async {
    var interests = const <String>[];
    var precision = LocationPrecision.city;
    try {
      final prefs = _preferences;
      if (prefs != null) {
        interests = [for (final i in await prefs.loadInterests()) i.name];
        precision = await prefs.loadPrecision();
      }
    } catch (error) {
      debugPrint('No se pudo leer el perfil invisible: $error');
    }
    return MatchProfile(
      country: ubicacion?.pais,
      city: ubicacion?.ciudad,
      interests: interests,
      cityGeo: ubicacion?.centroCiudad,
      // E6-04: el cuadro de 500 m solo sale del teléfono si lo elegiste.
      fineGeo: precision == LocationPrecision.fine ? ubicacion?.cuadro500m : null,
    );
  }

  /// E7: entrar o salir de una sala. Cancela la búsqueda vigente y cambia el contador.
  Future<void> changeRoom(String? newRoom) async {
    if (_room == newRoom) return;

    if (isSearching || isStarting) {
      await stopSearching();
    }

    await _matchSubscription?.cancel();
    _room = newRoom;
    _watchCount();
    notifyListeners();
  }

  Future<void> changeScope(ScopeOption newScope) async {
    if (_scope == newScope) return;

    if (isSearching || isStarting) {
      await stopSearching();
    }

    await _matchSubscription?.cancel();
    _scope = newScope;
    _watchCount();
    notifyListeners();
  }

  Future<void> finishEncounter() async {
    if (matchResult == null) return;

    try {
      await _matchSubscription?.cancel();
      await _matchmakingService.cancelRequest().timeout(const Duration(seconds: 4));
      errorMessage = null;
    } catch (_) {
      errorMessage = 'No se pudo cerrar el encuentro.';
    } finally {
      matchResult = null;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _windowTimer?.cancel();
    unawaited(_connectionSubscription?.cancel());
    unawaited(_countSubscription?.cancel());
    unawaited(_matchSubscription?.cancel());

    if (isSearching || isStarting) {
      unawaited(_matchmakingService.cancelRequest());
      unawaited(_service.stopSearching());
    }

    super.dispose();
  }
}
