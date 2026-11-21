import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

/// E4: el intercambio de fotos de un encuentro, en Realtime Database.
///
///   `encuentros/{matchId}/fotos/{uid}` = la foto en base64
///
/// Cada uno escribe solo su foto (lo exigen las reglas) y lee la del otro. Al terminar,
/// cada uno borra la suya: la foto no queda guardada en ningún lado.
class PhotoService {
  PhotoService({FirebaseAuth? auth, FirebaseDatabase? database})
    : _auth = auth ?? FirebaseAuth.instance,
      _database = database ?? FirebaseDatabase.instance;

  final FirebaseAuth _auth;
  final FirebaseDatabase _database;

  DatabaseReference _foto(String matchId, String uid) =>
      _database.ref('encuentros/$matchId/fotos/$uid');

  /// Sube mi foto. Si me desconecto de golpe, Firebase la borra sola.
  Future<void> enviar(String matchId, Uint8List jpg) async {
    final ref = _foto(matchId, _auth.currentUser!.uid);
    await ref.onDisconnect().remove();
    await ref.set(base64Encode(jpg));
  }

  /// Avisa cuando llega la foto de la otra persona.
  Stream<Uint8List> escuchar(String matchId, String partnerUid) =>
      _foto(matchId, partnerUid).onValue
          .map((evento) => evento.snapshot.value)
          .where((valor) => valor is String)
          .map((valor) => base64Decode(valor! as String));

  /// Borra mi foto (al terminar de ver, o si salgo antes).
  Future<void> borrarMia(String matchId) async {
    final ref = _foto(matchId, _auth.currentUser!.uid);
    await ref.onDisconnect().cancel();
    await ref.remove();
  }
}
