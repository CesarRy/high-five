import 'package:flutter/foundation.dart';

import '../repositories/user_preferences_repository.dart';
import '../services/room_service.dart';

/// E7: estado de la sala (crear, entrar, recuperar al volver, salir).
class RoomViewModel extends ChangeNotifier {
  RoomViewModel({
    required RoomService service,
    required UserPreferencesRepository preferences,
  })  : _service = service,
        _preferences = preferences;

  final RoomService _service;
  final UserPreferencesRepository _preferences;

  String? code;
  bool isBusy = false;
  String? errorMessage;

  /// Aviso de una sola vez, por ejemplo «La sala ABCD ya no está activa».
  String? notice;

  /// E7-03: al abrir la app, recupera la sala guardada si sigue activa.
  Future<void> restore() async {
    final saved = await _preferences.loadRoom();
    if (saved == null) return;

    if (await _service.isActiveMember(saved)) {
      code = saved;
    } else {
      await _preferences.saveRoom(null);
      notice = 'La sala $saved ya no está activa.';
    }
    notifyListeners();
  }

  Future<bool> create() => _run(_service.create);

  Future<bool> join(String input) => _run(() => _service.join(input));

  /// Salir es explícito. Si falla la red, igual se olvida localmente.
  Future<void> leave() async {
    final current = code;
    if (current == null) return;
    isBusy = true;
    notifyListeners();
    try {
      await _service.leave(current);
    } catch (error) {
      debugPrint('No se pudo salir de la sala en Firebase: $error');
    }
    await _preferences.saveRoom(null);
    code = null;
    errorMessage = null;
    isBusy = false;
    notifyListeners();
  }

  void clearNotice() => notice = null;

  Future<bool> _run(Future<String> Function() action) async {
    if (isBusy) return false;
    isBusy = true;
    errorMessage = null;
    notifyListeners();
    try {
      final previous = code;
      final next = await action();
      if (previous != null && previous != next) {
        await _service.leave(previous);
      }
      await _preferences.saveRoom(next);
      code = next;
      return true;
    } on RoomException catch (error) {
      errorMessage = error.message;
      return false;
    } catch (error) {
      debugPrint('Error de sala: $error');
      errorMessage = const RoomException(RoomError.failed).message;
      return false;
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }
}
