import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/scope_option.dart';
import '../services/location_service.dart';
import '../services/matchmaking_service.dart';
import '../services/presence_service.dart';

class PresenceViewModel extends ChangeNotifier {
  PresenceViewModel({
    required PresenceService service,
    required MatchmakingService matchmakingService,
    required ScopeOption initialScope,
    LocationService? locationService,
  })  : _service = service,
        _matchmakingService = matchmakingService,
        _locationService = locationService ?? LocationService(),
        _scope = initialScope {
    _watchConnection();
    _watchCount();
    unawaited(_ubicar());
  }

  final PresenceService _service;
  final MatchmakingService _matchmakingService;
  final LocationService _locationService;

  /// E5: tu país, ciudad y celda. `null` mientras el GPS responde.
  MiUbicacion? ubicacion;

  Future<void> _ubicar() async {
    ubicacion = await _locationService.obtener();
    _watchCount(); // «Mi país» y «Cerca» dependen de la ubicación
    notifyListeners();
  }

  ScopeOption _scope;
  ScopeOption get scope => _scope;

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
        notifyListeners();
      },
      onError: (_) {
        errorMessage = 'No se pudo recibir el resultado del encuentro.';
        notifyListeners();
      },
    );
  }

  Future<void> startSearching() async {
    if (isSearching || isStarting) return;

    isStarting = true;
    errorMessage = null;
    matchResult = null;
    notifyListeners();

    _watchMyMatch();

    try {
      await _service.startSearching(
        scope: _scope,
        countryCode: _countryCode,
        cell: _cell,
      );

      await _matchmakingService.requestMatch(
        scope: _scope,
        countryCode: _countryCode,
        cell: _cell,
        myCountry: ubicacion?.pais,
        myCity: ubicacion?.ciudad,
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

      errorMessage = 'No se pudo iniciar la búsqueda: $error';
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
      await _matchmakingService.cancelRequest();
      matchResult = null;
      errorMessage = null;
    } catch (_) {
      errorMessage = 'No se pudo cerrar el encuentro.';
    }

    notifyListeners();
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