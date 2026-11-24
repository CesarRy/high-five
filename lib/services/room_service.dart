import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart' show debugPrint;

/// Por qué no se pudo entrar a una sala.
enum RoomError { invalidFormat, notFound, expired, failed }

class RoomException implements Exception {
  const RoomException(this.error);

  final RoomError error;

  String get message => switch (error) {
    RoomError.invalidFormat => 'El código son 4 letras.',
    RoomError.notFound => 'No existe una sala con ese código.',
    RoomError.expired => 'Esa sala ya expiró.',
    RoomError.failed => 'No se pudo conectar con la sala. Inténtalo de nuevo.',
  };

  @override
  String toString() => message;
}

/// E7: salas con código de cuatro letras, en Realtime Database.
///
///   rooms/{CODE}/meta            { host, createdAt }   (lo puede leer cualquier sesión)
///   rooms/{CODE}/members/{uid}   true                  (solo lo leen los miembros)
///   rooms/{CODE}/presence/{uid}  { status }            (contador de la sala, solo miembros)
///
/// Una sala dura [lifetime] desde que se crea. Las reglas impiden entrar a una vencida.
class RoomService {
  RoomService({
    FirebaseAuth? auth,
    FirebaseDatabase? database,
    Random? random,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _database = database ?? FirebaseDatabase.instance,
        _random = random ?? Random.secure();

  final FirebaseAuth _auth;
  final FirebaseDatabase _database;
  final Random _random;

  static const Duration lifetime = Duration(hours: 12);

  /// Sin I ni O para no confundirlas con 1 y 0 al dictar el código.
  static const String _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ';

  static final RegExp _codePattern = RegExp(r'^[A-Z]{4}$');

  /// Normaliza lo que escribe la persona: «ab cd» → «ABCD». `null` si no son 4 letras.
  static String? normalize(String input) {
    final code = input.replaceAll(RegExp(r'\s'), '').toUpperCase();
    return _codePattern.hasMatch(code) ? code : null;
  }

  String _generate() => List.generate(
    4,
    (_) => _alphabet[_random.nextInt(_alphabet.length)],
  ).join();

  String get _uid {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('No hay una sesión de Firebase activa.');
    return uid;
  }

  DatabaseReference _room(String code) => _database.ref('rooms/$code');

  /// E7-01: crea una sala con un código libre y entra como anfitrión.
  Future<String> create() async {
    final uid = _uid;
    // Las reglas solo dejan escribir `meta` si el código no existe: si choca, se prueba otro.
    for (var intento = 0; intento < 5; intento++) {
      final code = _generate();
      try {
        await _room(code).child('meta').set({
          'host': uid,
          'createdAt': ServerValue.timestamp,
        });
      } on FirebaseException catch (error) {
        if (error.code == 'permission-denied') continue;
        rethrow;
      }
      await _room(code).child('members/$uid').set(true);
      return code;
    }
    throw const RoomException(RoomError.failed);
  }

  /// E7-02: valida el código y entra a la sala.
  Future<String> join(String input) async {
    final code = normalize(input);
    if (code == null) throw const RoomException(RoomError.invalidFormat);

    try {
      await _checkActive(code);
    } on FirebaseException catch (error) {
      debugPrint('No se pudo leer la sala $code: ${error.code} ${error.message}');
      throw const RoomException(RoomError.failed);
    }

    try {
      await _room(code).child('members/$_uid').set(true);
      return code;
    } on FirebaseException catch (error) {
      debugPrint('No se pudo entrar a la sala $code: ${error.code} ${error.message}');
      // Si la sala venció entre la lectura y la escritura, las reglas la rechazan.
      if (error.code == 'permission-denied') {
        throw const RoomException(RoomError.expired);
      }
      throw const RoomException(RoomError.failed);
    }
  }

  /// E7-03: ¿sigo siendo miembro de una sala activa? Para recuperarla al volver.
  Future<bool> isActiveMember(String code) async {
    try {
      await _checkActive(code);
      final member = await _room(code).child('members/$_uid').get();
      return member.value == true;
    } catch (_) {
      return false;
    }
  }

  /// E7-03: salir es explícito. Primero se borra lo que tenga en la sala (solicitud
  /// de encuentro y presencia) y al final la membresía: sin membresía, las reglas ya
  /// no dejarían borrar lo anterior y quedaría huérfano en la cola.
  Future<void> leave(String code) async {
    final uid = _uid;
    final request = _database.ref('matchmaking/room_$code/$uid');
    await request.onDisconnect().cancel();
    await request.remove();
    final presence = _room(code).child('presence/$uid');
    await presence.onDisconnect().cancel();
    await presence.remove();
    await _room(code).child('members/$uid').remove();
  }

  Future<void> _checkActive(String code) async {
    final meta = (await _room(code).child('meta').get()).value;
    if (meta is! Map) throw const RoomException(RoomError.notFound);

    final createdAt = meta['createdAt'];
    if (createdAt is! num) throw const RoomException(RoomError.notFound);

    final offset = (await _database.ref('.info/serverTimeOffset').once()).snapshot.value;
    final now = DateTime.now().millisecondsSinceEpoch + ((offset as num?)?.toInt() ?? 0);
    if (createdAt.toInt() + lifetime.inMilliseconds < now) {
      throw const RoomException(RoomError.expired);
    }
  }
}
