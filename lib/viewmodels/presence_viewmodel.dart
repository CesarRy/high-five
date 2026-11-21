import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/scope_option.dart';
import '../services/presence_service.dart';

class PresenceViewModel extends ChangeNotifier {
  PresenceViewModel({
    required PresenceService service,
    required ScopeOption initialScope,
  }) : _service = service,
       _scope = initialScope {
    _watchConnection();
    _watchCount();
  }

  final PresenceService _service;

  ScopeOption _scope;
  ScopeOption get scope => _scope;

  bool isSearching = false;
  bool isStarting = false;
  bool isConnected = false;
  int availableCount = 0;
  String? errorMessage;

  StreamSubscription<bool>? _connectionSubscription;
  StreamSubscription<int>? _countSubscription;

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
          countryCode: _scope == ScopeOption.country ? 'PE' : null,
          cell: _scope == ScopeOption.nearby ? 'test001' : null,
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

  Future<void> startSearching() async {
    if (isSearching || isStarting) return;

    isStarting = true;
    errorMessage = null;
    notifyListeners();

    try {
      await _service.startSearching(
        scope: _scope,
        countryCode: _scope == ScopeOption.country ? 'PE' : null,
        cell: _scope == ScopeOption.nearby ? 'test001' : null,
      );
      isSearching = true;
    } catch (_) {
      errorMessage = 'No se pudo iniciar la búsqueda. Inténtalo de nuevo.';
    } finally {
      isStarting = false;
      notifyListeners();
    }
  }

  Future<void> stopSearching() async {
    if (!isSearching && !isStarting) return;

    isSearching = false;
    isStarting = false;
    notifyListeners();

    try {
      await _service.stopSearching();
      errorMessage = null;
    } catch (_) {
      errorMessage = 'No se pudo cancelar la búsqueda.';
      notifyListeners();
    }
  }

  /// Si se cambia el alcance durante una búsqueda, cancela esa búsqueda.
  Future<void> changeScope(ScopeOption newScope) async {
    if (_scope == newScope) return;

    if (isSearching || isStarting) {
      await stopSearching();
    }

    _scope = newScope;
    _watchCount();
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(_connectionSubscription?.cancel());
    unawaited(_countSubscription?.cancel());

    if (isSearching || isStarting) {
      unawaited(_service.stopSearching());
    }

    super.dispose();
  }
}
