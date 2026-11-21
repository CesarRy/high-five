import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import '../models/scope_option.dart';

class MatchResult {
  const MatchResult({
    required this.matchId,
    required this.partnerUid,
    required this.deltaMs,
    this.partnerCountry,
    this.partnerCity,
  });

  final String matchId;
  final String partnerUid;
  final int deltaMs;

  /// E5: de dónde es la otra persona (solo país y ciudad).
  final String? partnerCountry;
  final String? partnerCity;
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

  String _scopeKey({
    required ScopeOption scope,
    String? countryCode,
    String? cell,
  }) {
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
  }) {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw StateError('No hay una sesión de Firebase activa.');
    }

    final key = _scopeKey(
      scope: scope,
      countryCode: countryCode,
      cell: cell,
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
        partnerCountry: value['partnerCountry'] as String?,
        partnerCity: value['partnerCity'] as String?,
      );
    });
  }

  /// Publica la solicitud y trata de emparejarla mediante una transacción.
  Future<void> requestMatch({
    required ScopeOption scope,
    String? countryCode,
    String? cell,
    String? myCountry,
    String? myCity,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw StateError('No hay una sesión de Firebase activa.');
    }

    final key = _scopeKey(
      scope: scope,
      countryCode: countryCode,
      cell: cell,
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
      'country': ?myCountry,
      'city': ?myCity,
    });

    final ownSnapshot = await requestRef.get();
    final ownValue = ownSnapshot.value;

    if (ownValue is! Map) {
      throw StateError('No se pudo leer la solicitud recién creada.');
    }

    final ownRequestSeed = Map<String, dynamic>.from(ownValue);
    await queueRef.get();

    final transaction = await queueRef.runTransaction((currentData) {

      final queue = <String, Map<String, dynamic>>{};

      if (currentData is Map) {
        for (final entry in currentData.entries) {
          if (entry.value is Map) {
            queue[entry.key.toString()] =
            Map<String, dynamic>.from(entry.value as Map);
          }
        }
      }

      queue.putIfAbsent(
        uid,
            () => Map<String, dynamic>.from(ownRequestSeed),
      );

      final ownRequest = queue[uid]!;
      if (ownRequest['status'] != 'waiting') {
        return Transaction.success(queue);
      }

      final ownTime = _timestamp(ownRequest['requestedAt']);
      if (ownTime == null) return Transaction.abort();



      final candidates = <MapEntry<String, Map<String, dynamic>>>[];

      for (final entry in queue.entries) {
        if (entry.key == uid || entry.value['status'] != 'waiting') {
          continue;
        }

        final otherTime = _timestamp(entry.value['requestedAt']);
        if (otherTime == null) continue;

        final difference = (ownTime - otherTime).abs();
        if (difference <= _windowMs) {
          candidates.add(entry);
        }
      }

      candidates.sort((a, b) {
        final aTime = _timestamp(a.value['requestedAt'])!;
        final bTime = _timestamp(b.value['requestedAt'])!;
        return (ownTime - aTime).abs().compareTo((ownTime - bTime).abs());
      });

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
      final otherRequest = candidate.value;
      final otherTime = _timestamp(otherRequest['requestedAt'])!;
      final deltaMs = (ownTime - otherTime).abs();

      final requestIds = [
        requestId,
        otherRequest['requestId'] as String,
      ]..sort();

      final matchId = '${requestIds[0]}_${requestIds[1]}';

      ownRequest
        ..['status'] = 'matched'
        ..['matchId'] = matchId
        ..['partnerUid'] = candidate.key
        ..['deltaMs'] = deltaMs
        ..['partnerCountry'] = otherRequest['country']
        ..['partnerCity'] = otherRequest['city'];

      otherRequest
        ..['status'] = 'matched'
        ..['matchId'] = matchId
        ..['partnerUid'] = uid
        ..['deltaMs'] = deltaMs
        ..['partnerCountry'] = ownRequest['country']
        ..['partnerCity'] = ownRequest['city'];

      return Transaction.success(queue);
    }, applyLocally: false);
    if (!transaction.committed) {
      throw StateError(
        'Firebase no confirmó la transacción de matchmaking.',
      );
    }
  }

  Future<void> cancelRequest() async {
    final requestRef = _activeRequestRef;
    if (requestRef == null) return;

    await requestRef.onDisconnect().cancel();
    await requestRef.remove();
    _activeRequestRef = null;
  }

  static int? _timestamp(Object? value) {
    return value is num ? value.toInt() : null;
  }
}