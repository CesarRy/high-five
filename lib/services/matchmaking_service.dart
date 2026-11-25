import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import '../models/scope_option.dart';
import 'affinity.dart';
import 'statistics_service.dart';

class MatchResult {
  const MatchResult({
    required this.matchId,
    required this.partnerUid,
    required this.deltaMs,
    required this.scopeKey,
    this.partnerCountry,
    this.partnerCity,
    this.sharedInterests = const [],
    this.distanceKm,
    this.distanceFine = false,
  });

  final String matchId;
  final String partnerUid;
  final int deltaMs;

  /// La cola (`matchmaking/{scopeKey}`) donde se emparejaron. E8 la usa para que las
  /// reglas comprueben que esta sesión de verdad participa en el encuentro.
  final String scopeKey;

  /// E5: de dónde es la otra persona (solo país y ciudad).
  final String? partnerCountry;
  final String? partnerCity;

  /// E6-02: solo los intereses en común (nunca la lista completa del otro).
  final List<String> sharedInterests;

  /// E6-05: distancia calculada con lo que ambos permiten. `null` si no se pudo.
  final double? distanceKm;

  /// `true` si se usaron los cuadros de 500 m (ambos lo eligieron).
  final bool distanceFine;
}

/// Lo que se manda con la solicitud: nunca coordenadas exactas.
class MatchProfile {
  const MatchProfile({
    this.country,
    this.city,
    this.interests = const [],
    this.cityGeo,
    this.fineGeo,
  });

  final String? country;
  final String? city;
  final List<String> interests;

  /// Centro de la ciudad.
  final ({double lat, double lon})? cityGeo;

  /// Cuadro de ~500 m. Solo si la persona eligió «500 m».
  final ({double lat, double lon})? fineGeo;
}

class MatchmakingBlocked implements Exception {
  const MatchmakingBlocked(this.remainingMinutes);

  final int remainingMinutes;
}

class MatchmakingService {
  MatchmakingService({
    FirebaseAuth? auth,
    FirebaseDatabase? database,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _database = database ?? FirebaseDatabase.instance;

  final FirebaseAuth _auth;
  final FirebaseDatabase _database;

  static const int _windowMs = 15000;

  DatabaseReference? _activeRequestRef;

  static String scopeKey({
    required ScopeOption scope,
    String? countryCode,
    String? cell,
    String? room,
  }) {
    // E7: dentro de una sala, solo se busca entre sus miembros.
    if (room != null) return 'room_$room';
    return switch (scope) {
      ScopeOption.world => 'world',
      ScopeOption.country => 'country_${countryCode ?? 'unknown'}',
      ScopeOption.nearby => 'nearby_${cell ?? 'unknown'}',
    };
  }

  DatabaseReference _queueRef(String scopeKey) {
    return _database.ref('matchmaking/$scopeKey');
  }

  DatabaseReference _requestRef(String scopeKey, String uid) {
    return _queueRef(scopeKey).child(uid);
  }

  /// Se suscribe al resultado de la solicitud de esta sesión.
  Stream<MatchResult?> watchMyMatch({
    required ScopeOption scope,
    String? countryCode,
    String? cell,
    String? room,
  }) {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw StateError('No hay una sesión de Firebase activa.');
    }

    final key = scopeKey(
      scope: scope,
      countryCode: countryCode,
      cell: cell,
      room: room,
    );

    return _requestRef(key, uid).onValue.map((event) {
      final value = event.snapshot.value;
      if (value is! Map || value['status'] != 'matched') return null;

      final matchId = value['matchId'];
      final partnerUid = value['partnerUid'];
      final deltaMs = value['deltaMs'];

      if (matchId is! String ||
          partnerUid is! String ||
          deltaMs is! num) {
        return null;
      }

      return MatchResult(
        matchId: matchId,
        partnerUid: partnerUid,
        deltaMs: deltaMs.toInt(),
        scopeKey: key,
        partnerCountry: value['partnerCountry'] as String?,
        partnerCity: value['partnerCity'] as String?,
        sharedInterests: [
          if (value['sharedInterests'] is List)
            ...(value['sharedInterests'] as List).whereType<String>(),
        ],
        distanceKm: (value['distanceKm'] as num?)?.toDouble(),
        distanceFine: value['distanceFine'] == true,
      );
    });
  }

  /// E9: solo esta sesión puede consultar cuándo empezó su bloqueo.
  Future<void> checkBlock() async {
    final uid = _auth.currentUser!.uid;
    final snapshot = await _database.ref('moderacion/$uid/ronda/bloqueo').get();
    final startedAt = snapshot.value;
    if (startedAt is! num) return;

    final serverOffset = await _database.ref('.info/serverTimeOffset').onValue.first;
    final offset = serverOffset.snapshot.value;
    final now = DateTime.now().millisecondsSinceEpoch + (offset is num ? offset : 0);
    final remaining = startedAt + const Duration(hours: 1).inMilliseconds - now;
    if (remaining > 0) throw MatchmakingBlocked((remaining / 60000).ceil());
  }

  /// Publica la solicitud y trata de emparejarla mediante una transacción.
  Future<void> requestMatch({
    required ScopeOption scope,
    String? countryCode,
    String? cell,
    String? room,
    MatchProfile profile = const MatchProfile(),
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw StateError('No hay una sesión de Firebase activa.');
    }

    await checkBlock();

    final key = scopeKey(
      scope: scope,
      countryCode: countryCode,
      cell: cell,
      room: room,
    );
    final queueRef = _queueRef(key);
    final requestRef = _requestRef(key, uid);
    final requestId = _database.ref('matchmaking').push().key!;

    _activeRequestRef = requestRef;

    await requestRef.onDisconnect().remove();
    await requestRef.set({
      'status': 'waiting',
      'requestId': requestId,
      'requestedAt': ServerValue.timestamp,
      // E5: se guardan para que la otra persona vea de dónde eres.
      'country': ?profile.country,
      'city': ?profile.city,
      // E6: intereses y puntos aproximados. Solo sirven para calcular afinidad y
      // distancia dentro de la transacción; al otro le llegan los resultados.
      if (profile.interests.isNotEmpty) 'interests': profile.interests,
      if (profile.cityGeo case final g?) 'cityGeo': {'lat': g.lat, 'lon': g.lon},
      if (profile.fineGeo case final g?) 'fineGeo': {'lat': g.lat, 'lon': g.lon},
    });

    final ownSnapshot = await requestRef.get();
    final ownValue = ownSnapshot.value;

    if (ownValue is! Map) {
      throw StateError('No se pudo leer la solicitud recién creada.');
    }

    final ownRequestSeed = Map<String, dynamic>.from(ownValue);
    await queueRef.get();

    final skipped = <String>{};
    String? candidateUid;
    Future<TransactionResult> attempt() => queueRef.runTransaction((currentData) {
      candidateUid = null;

    String? newMatchId;
    final countries = <String>{};
    final transaction = await queueRef.runTransaction((currentData) {
      newMatchId = null;
      countries.clear();
      final queue = <String, Map<String, dynamic>>{};

      if (currentData is Map) {
        for (final entry in currentData.entries) {
          if (entry.value is Map) {
            queue[entry.key.toString()] =
            Map<String, dynamic>.from(entry.value as Map);
          }
        }
      } else if (currentData == null) {
        // La primera llamada del SDK puede llegar sin la cola en memoria.
        queue[uid] = Map<String, dynamic>.from(ownRequestSeed);
      }

      final ownRequest = queue[uid];
      if (ownRequest == null || ownRequest['requestId'] != requestId) {
        return Transaction.abort();
      }
      if (ownRequest['status'] != 'waiting') {
        return Transaction.success(queue);
      }

      final ownTime = _timestamp(ownRequest['requestedAt']);
      if (ownTime == null) return Transaction.abort();



      final candidates = <MapEntry<String, Map<String, dynamic>>>[];

      for (final entry in queue.entries) {
        if (entry.key == uid || skipped.contains(entry.key) || entry.value['status'] != 'waiting') {
          continue;
        }

        final otherTime = _timestamp(entry.value['requestedAt']);
        if (otherTime == null) continue;

        final difference = (ownTime - otherTime).abs();
        if (difference <= _windowMs) {
          candidates.add(entry);
        }
      }

      // E6-02: primero quien comparte más intereses; si empatan, el más cercano en tiempo.
      final ownInterests = _list(ownRequest['interests']);
      int sharedWith(Map<String, dynamic> other) =>
          Affinity.shared(ownInterests, _list(other['interests'])).length;
      int deltaWith(Map<String, dynamic> other) =>
          (ownTime - _timestamp(other['requestedAt'])!).abs();

      candidates.sort(
        (a, b) => Affinity.compareCandidates(
          sharedA: sharedWith(a.value),
          deltaA: deltaWith(a.value),
          sharedB: sharedWith(b.value),
          deltaB: deltaWith(b.value),
        ),
      );

      if (candidates.isEmpty) {
        // Retira solicitudes pendientes que ya quedaron fuera de la ventana.
        queue.removeWhere((otherUid, request) {
          if (otherUid == uid || request['status'] != 'waiting') return false;
          final otherTime = _timestamp(request['requestedAt']);
          return otherTime != null && otherTime < ownTime - _windowMs;
        });

        return Transaction.success(queue);
      }

      final candidate = candidates.first;
      candidateUid = candidate.key;
      final otherRequest = candidate.value;
      final otherTime = _timestamp(otherRequest['requestedAt'])!;
      final deltaMs = (ownTime - otherTime).abs();

      final requestIds = [
        requestId,
        otherRequest['requestId'] as String,
      ]..sort();

      final matchId = '${requestIds[0]}_${requestIds[1]}';
      newMatchId = matchId;
      if (ownRequest['country'] case final String country) countries.add(country);
      if (otherRequest['country'] case final String country) countries.add(country);
      final shared = Affinity.shared(
        ownInterests,
        _list(otherRequest['interests']),
      );
      final distance = Affinity.distanceBetween(ownRequest, otherRequest);

      ownRequest
        ..['status'] = 'matched'
        ..['matchId'] = matchId
        ..['partnerUid'] = candidate.key
        ..['deltaMs'] = deltaMs
        ..['partnerCountry'] = otherRequest['country']
        ..['partnerCity'] = otherRequest['city'];
      _attachSharedResult(ownRequest, shared, distance);

      otherRequest
        ..['status'] = 'matched'
        ..['matchId'] = matchId
        ..['partnerUid'] = uid
        ..['deltaMs'] = deltaMs
        ..['partnerCountry'] = ownRequest['country']
        ..['partnerCity'] = ownRequest['city'];
      _attachSharedResult(otherRequest, shared, distance);

      return Transaction.success(queue);
    }, applyLocally: false);
    while (true) {
      try {
        final transaction = await attempt();
        if (!transaction.committed) {
          throw StateError('Firebase no confirmó la solicitud de búsqueda.');
        }
        return;
      } on FirebaseException catch (error) {
        if (error.code != 'permission-denied') rethrow;
        await checkBlock();
        final rejected = candidateUid;
        if (rejected == null || !skipped.add(rejected)) rethrow;
        // Las reglas excluyen a esa sesión sin hacer públicos los reportes.
      }
    }
    if (newMatchId case final String matchId) {
      try {
        await StatisticsService(database: _database)
            .recordMatch(matchId, key, countries)
            .timeout(const Duration(seconds: 4));
      } catch (error) {
        // El encuentro sigue normalmente si el agregado no está disponible.
        debugPrint('No se pudo actualizar el resumen global: $error');
      }
    }
  }

  Future<void> cancelRequest() async {
    final requestRef = _activeRequestRef;
    if (requestRef == null) return;

    // Se olvida antes de borrar: si el borrado falla, no se reintenta una referencia
    // vieja (y el onDisconnect de Firebase la limpia igual al cerrar la conexión).
    _activeRequestRef = null;
    try {
      await requestRef.onDisconnect().cancel();
      await requestRef.remove();
    } on FirebaseException catch (error) {
      // E7: al salir de una sala, RoomService.leave ya la borró y sin membresía
      // las reglas rechazan tocarla. No queda nada que limpiar.
      if (error.code != 'permission-denied') rethrow;
    }
  }

  /// Guarda en la solicitud emparejada solo el resultado y borra los datos de entrada
  /// (intereses y puntos): así no quedan a la vista mientras dura el encuentro.
  static void _attachSharedResult(
    Map<String, dynamic> request,
    List<String> shared,
    ({double km, bool fine})? distance,
  ) {
    request
      ..remove('interests')
      ..remove('cityGeo')
      ..remove('fineGeo')
      ..['sharedInterests'] = shared.isEmpty ? null : shared;
    if (distance != null) {
      request
        ..['distanceKm'] = double.parse(distance.km.toStringAsFixed(1))
        ..['distanceFine'] = distance.fine;
    }
  }

  static List<Object?> _list(Object? value) {
    if (value is List) return value;
    // RTDB puede devolver listas como mapas {0: …, 1: …}.
    if (value is Map) return value.values.toList();
    return const [];
  }

  static int? _timestamp(Object? value) {
    return value is num ? value.toInt() : null;
  }
}
