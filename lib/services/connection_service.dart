import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

/// E8: «Conectar» dentro de un encuentro, en Realtime Database.
///
///   `encuentros/{matchId}/miembros/{uid}`  = scopeKey de la cola donde se emparejó
///   `encuentros/{matchId}/conectar/{uid}`  = usuario de Instagram (sin «@»)
///
/// Las reglas hacen cumplir la privacidad, no solo la app:
///  * Solo quien quedó emparejado en ese encuentro puede registrarse como miembro.
///  * Cada uno escribe solo su propio `conectar`.
///  * El `conectar` del otro solo se puede leer si yo también escribí el mío. Así, una
///    intención unilateral no se puede ver y nadie recibe una señal de rechazo.
///
/// Todo es temporal: al salir del encuentro (o al perder la conexión) se borra.
class ConnectionService {
  ConnectionService({FirebaseAuth? auth, FirebaseDatabase? database})
    : _auth = auth ?? FirebaseAuth.instance,
      _database = database ?? FirebaseDatabase.instance;

  final FirebaseAuth _auth;
  final FirebaseDatabase _database;

  String get _uid {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('No hay una sesión de Firebase activa.');
    return uid;
  }

  DatabaseReference _member(String matchId, String uid) =>
      _database.ref('encuentros/$matchId/miembros/$uid');

  DatabaseReference _intent(String matchId, String uid) =>
      _database.ref('encuentros/$matchId/conectar/$uid');

  /// Me registra como participante del encuentro. Las reglas lo comprueban contra
  /// mi solicitud emparejada en `matchmaking/{scopeKey}`.
  Future<void> join(String matchId, String scopeKey) async {
    final ref = _member(matchId, _uid);
    await ref.onDisconnect().remove();
    await ref.set(scopeKey);
  }

  /// E8-02: publica mi intención de conectar, con el Instagram que compartiría.
  Future<void> connect(String matchId, String instagram) async {
    final ref = _intent(matchId, _uid);
    await ref.onDisconnect().remove();
    await ref.set(instagram);
  }

  /// E8-03: el Instagram de la otra persona, que llega solo si ella también tocó
  /// «Conectar». Escuchar únicamente después de [connect]: antes, las reglas lo niegan.
  Stream<String?> watchPartner(String matchId, String partnerUid) =>
      _intent(matchId, partnerUid).onValue.map((event) {
        final value = event.snapshot.value;
        return value is String && value.isNotEmpty ? value : null;
      });

  /// E8-04: al terminar el encuentro, borro mi intención y mi registro.
  Future<void> leave(String matchId) async {
    final uid = _uid;
    for (final ref in [_intent(matchId, uid), _member(matchId, uid)]) {
      await ref.onDisconnect().cancel();
      await ref.remove();
    }
  }
}
