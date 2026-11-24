import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

import '../models/scope_option.dart';

class PresenceService {
  PresenceService({
    FirebaseAuth? auth,
    FirebaseDatabase? database,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _database = database ?? FirebaseDatabase.instance;

  final FirebaseAuth _auth;
  final FirebaseDatabase _database;

  DatabaseReference get _presenceRef => _database.ref('presence');

  DatabaseReference _userPresenceRef(String uid) {
    return _presenceRef.child(uid);
  }

  /// E7: dentro de una sala la presencia va en `rooms/{code}/presence`, que solo
  /// leen sus miembros. Así no aparece en el contador global ni expone el código.
  DatabaseReference _roomPresenceRef(String room) =>
      _database.ref('rooms/$room/presence');

  /// El registro publicado por [startSearching], para poder borrarlo después.
  DatabaseReference? _activeRef;

  /// Publica que este usuario está buscando.
  /// Firebase Auth proporciona el UID anónimo para identificar su registro.
  Future<void> startSearching({
    required ScopeOption scope,
    String? countryCode,
    String? cell,
    String? room,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw StateError('No hay una sesión de Firebase activa.');
    }

    if (room != null) {
      final roomRef = _roomPresenceRef(room).child(uid);
      _activeRef = roomRef;
      await roomRef.onDisconnect().remove();
      await roomRef.set({'status': 'searching'});
      return;
    }

    final userRef = _userPresenceRef(uid);
    _activeRef = userRef;

    final presence = <String, Object>{
      'status': 'searching',
      'scope': scope.name,
      if (scope == ScopeOption.country && countryCode != null)
        'countryCode': countryCode,
      if (scope == ScopeOption.nearby && cell != null) 'cell': cell,
    };

    // Si la conexión se corta, Firebase elimina este registro.
    await userRef.onDisconnect().remove();
    await userRef.set(presence);
  }

  /// Deja de anunciar que este usuario está buscando.
  Future<void> stopSearching() async {
    final userRef = _activeRef;
    if (userRef == null) return;

    // Se olvida antes de borrar: si el borrado falla, no se reintenta una referencia
    // vieja (y el onDisconnect de Firebase la limpia igual al cerrar la conexión).
    _activeRef = null;
    try {
      await userRef.onDisconnect().cancel();
      await userRef.remove();
    } on FirebaseException catch (error) {
      // E7: al salir de una sala, RoomService.leave ya la borró y sin membresía
      // las reglas rechazan tocarla. No queda nada que limpiar.
      if (error.code != 'permission-denied') rethrow;
    }
  }

  /// Escucha cuántas otras personas están disponibles en el mismo alcance.
  Stream<int> watchAvailableCount({
    required ScopeOption scope,
    String? countryCode,
    String? cell,
    String? room,
  }) {
    final ownUid = _auth.currentUser?.uid;

    if (room != null) {
      return _roomPresenceRef(room).onValue.map((event) {
        final value = event.snapshot.value;
        if (value is! Map) return 0;
        return value.entries.where((entry) {
          final data = entry.value;
          return entry.key.toString() != ownUid &&
              data is Map &&
              data['status'] == 'searching';
        }).length;
      });
    }

    return _presenceRef.onValue.map((event) {
      final value = event.snapshot.value;
      if (value is! Map) return 0;

      return value.entries.where((entry) {
        final uid = entry.key.toString();
        final data = entry.value;

        if (uid == ownUid || data is! Map) return false;
        if (data['status'] != 'searching') return false;
        if (data['scope'] != scope.name) return false;

        switch (scope) {
          case ScopeOption.world:
            return true;
          case ScopeOption.country:
            return data['countryCode'] == countryCode;
          case ScopeOption.nearby:
            return cell != null && data['cell'] == cell;
        }
      }).length;
    });
  }

  /// Escucha si la app está conectada a Realtime Database.
  Stream<bool> watchConnection() {
    return _database
        .ref('.info/connected')
        .onValue
        .map((event) => event.snapshot.value == true);
  }
}