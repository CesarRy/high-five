import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

class ReportService {
  ReportService({FirebaseAuth? auth, FirebaseDatabase? database})
    : _auth = auth ?? FirebaseAuth.instance,
      _database = database ?? FirebaseDatabase.instance;

  final FirebaseAuth _auth;
  final FirebaseDatabase _database;

  Future<void> report(String matchId, String partnerUid) async {
    final uid = _auth.currentUser!.uid;
    final moderation = 'moderacion/$partnerUid';
    final veto = '$moderation/vetos/$uid';
    final vetoRef = _database.ref(veto);
    if ((await vetoRef.get()).exists) return;

    // El contador es privado. Firebase acepta solo el paso que corresponde a
    // la ronda actual, junto con el veto de esta sesión en la misma escritura.
    for (final (count, startBlock) in [
      (1, false),
      (2, false),
      (3, true),
      (3, false),
    ]) {
      try {
        await _database.ref().update({
          veto: matchId,
          '$moderation/ronda/cantidad': count,
          '$moderation/ronda/fecha': ServerValue.timestamp,
          if (startBlock) '$moderation/ronda/bloqueo': ServerValue.timestamp,
          'encuentros/$matchId/conectar/$uid': null,
          'encuentros/$matchId/fotos/$uid': null,
        });
        return;
      } on FirebaseException catch (error) {
        if (error.code != 'permission-denied') rethrow;
      }
    }
    if ((await vetoRef.get()).exists) return;
    throw StateError('No se pudo registrar el reporte.');
  }
}
