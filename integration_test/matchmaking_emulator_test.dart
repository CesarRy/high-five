// Prueba E6/E7 con el código real (transacción incluida) contra los emuladores
// locales de Firebase. NUNCA toca el Firebase real: Auth y Database se apuntan al
// emulador antes de cualquier llamada.
//
//   1. Emuladores (necesita Java 11+; proyecto demo-, no toca el Firebase real):
//      firebase emulators:start --only auth,database --project demo-high-five \
//        --config firebase.emulator.json
//   2. En otra terminal, con un simulador de iOS encendido:
//      flutter test integration_test -d <simulador> --dart-define=EMU_HOST=127.0.0.1
//      o con un emulador de Android (10.0.2.2 es la PC vista desde el emulador; el
//      build de debug permite HTTP solo hacia esa dirección):
//      flutter test integration_test -d emulator-5554 --dart-define=EMU_HOST=10.0.2.2
//
// No corre en el CI: necesita simulador y emuladores.
//
// Tres "apps" de Firebase en el mismo proceso = tres sesiones anónimas distintas.
import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:high_five/firebase_options.dart';
import 'package:high_five/models/scope_option.dart';
import 'package:high_five/services/connection_service.dart';
import 'package:high_five/services/matchmaking_service.dart';
import 'package:high_five/services/presence_service.dart';
import 'package:high_five/services/report_service.dart';
import 'package:high_five/services/room_service.dart';
import 'package:high_five/services/statistics_service.dart';
import 'package:integration_test/integration_test.dart';

const _host = String.fromEnvironment('EMU_HOST', defaultValue: 'localhost');
const _dbPort = int.fromEnvironment('EMU_DB_PORT', defaultValue: 9099);
const _authPort = int.fromEnvironment('EMU_AUTH_PORT', defaultValue: 9199);
const _ns = 'high-five-c34ba-default-rtdb';

class _Client {
  _Client(this.name, this.auth, this.db)
      : matchmaking = MatchmakingService(auth: auth, database: db),
        presence = PresenceService(auth: auth, database: db),
        rooms = RoomService(auth: auth, database: db),
        connections = ConnectionService(auth: auth, database: db);

  final String name;
  final FirebaseAuth auth;
  final FirebaseDatabase db;
  final MatchmakingService matchmaking;
  final PresenceService presence;
  final RoomService rooms;
  final ConnectionService connections;
  ReportService get reports => ReportService(auth: auth, database: db);
  StatisticsService get statistics => StatisticsService(database: db);

  String get uid => auth.currentUser!.uid;

  static Future<_Client> create(String name) async {
    final app = name == 'a'
        ? await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)
        : await Firebase.initializeApp(
            name: name,
            options: DefaultFirebaseOptions.currentPlatform,
          );
    final auth = FirebaseAuth.instanceFor(app: app);
    await auth.useAuthEmulator(_host, _authPort);
    final db = FirebaseDatabase.instanceFor(app: app);
    db.useDatabaseEmulator(_host, _dbPort);
    await auth.signInAnonymously();
    return _Client(name, auth, db);
  }

  /// Pide encuentro y espera el resultado (o null si no hubo en `wait`).
  Future<MatchResult?> requestAndWait({
    ScopeOption scope = ScopeOption.world,
    String? room,
    MatchProfile profile = const MatchProfile(),
    Duration wait = const Duration(seconds: 8),
  }) async {
    final result = matchmaking
        .watchMyMatch(scope: scope, room: room)
        .firstWhere((r) => r != null)
        .timeout(wait, onTimeout: () => null);
    await matchmaking.requestMatch(scope: scope, room: room, profile: profile);
    return result;
  }
}

/// Borra todo el emulador (no es la base real) entre pruebas.
Future<void> _clearEmulator() async {
  final client = HttpClient();
  final req = await client.deleteUrl(
    Uri.parse('http://$_host:$_dbPort/.json?ns=$_ns'),
  );
  req.headers.set('Authorization', 'Bearer owner');
  final res = await req.close();
  await res.drain<void>();
  client.close();
  if (res.statusCode != 200) {
    throw StateError('No se pudo limpiar el emulador: ${res.statusCode}');
  }
}

const _lima = (lat: -12.0464, lon: -77.0428);
const _surco = (lat: -12.1475, lon: -76.9925);
const _miraflores = (lat: -12.1225, lon: -77.0325);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late _Client a, b, c;

  setUpAll(() async {
    a = await _Client.create('a');
    b = await _Client.create('b');
    c = await _Client.create('c');
    expect({a.uid, b.uid, c.uid}, hasLength(3), reason: 'tres sesiones distintas');
  });

  setUp(_clearEmulator);
  tearDown(() async {
    for (final client in [a, b, c]) {
      await client.matchmaking.cancelRequest();
      await client.presence.stopSearching();
    }
  });

  testWidgets('E9: reportes privados, veto mutuo y bloqueo de una hora', (_) async {
    final d = await _Client.create('d');

    Future<void> report(_Client reporter) async {
      final matches = await Future.wait([reporter.requestAndWait(), b.requestAndWait()]);
      final match = matches.first!;
      await reporter.connections.join(match.matchId, match.scopeKey);

      final photo = reporter.db.ref('encuentros/${match.matchId}/fotos/${reporter.uid}');
      await photo.set('Zg==');
      await reporter.connections.connect(match.matchId, 'usuario');
      await reporter.reports.report(match.matchId, b.uid);
      await reporter.reports.report(match.matchId, b.uid); // Duplicado.
      expect((await photo.get()).exists, isFalse);
      expect((await reporter.db.ref('encuentros/${match.matchId}/conectar/${reporter.uid}').get()).exists, isFalse);

      await reporter.connections.leave(match.matchId);
      await reporter.matchmaking.cancelRequest();
      await b.matchmaking.cancelRequest();
    }

    await report(a);
    await b.matchmaking.checkBlock();
    final veto = 'moderacion/${b.uid}/vetos/${a.uid}';
    final denied = throwsA(isA<FirebaseException>());
    await expectLater(b.db.ref(veto).get(), denied);
    await expectLater(c.db.ref(veto).remove(), denied);
    await expectLater(a.db.ref(veto).remove(), denied);

    for (final (first, second) in [(a, b), (b, a)]) {
      await first.matchmaking.requestMatch(scope: ScopeOption.world);
      expect(await second.requestAndWait(wait: const Duration(seconds: 2)), isNull);
      await first.matchmaking.cancelRequest();
      await second.matchmaking.cancelRequest();
    }

    await report(c);
    await b.matchmaking.checkBlock();
    await report(d);
    await expectLater(
      b.matchmaking.checkBlock(),
      throwsA(isA<MatchmakingBlocked>().having((e) => e.remainingMinutes, 'minutos', 60)),
    );
    await expectLater(b.db.ref('matchmaking/world/${b.uid}').set({
      'status': 'waiting', 'requestId': 'blocked', 'requestedAt': ServerValue.timestamp,
    }), denied);

    // Cambiar solo la hora en el emulador evita esperar una hora para verificar el vencimiento.
    final http = HttpClient();
    try {
      final req = await http.putUrl(Uri.parse(
        'http://$_host:$_dbPort/moderacion/${b.uid}/ronda/bloqueo.json?ns=$_ns',
      ));
      req.headers.set('Authorization', 'Bearer owner');
      req.write(DateTime.now().subtract(const Duration(minutes: 61)).millisecondsSinceEpoch);
      final response = await req.close();
      await response.drain<void>();
      expect(response.statusCode, 200);
    } finally {
      http.close();
    }
    await b.matchmaking.checkBlock();
  });

  testWidgets('E12: los choques se agregan una vez y solo se leen los conteos', (_) async {
    final empty = await c.statistics.load();
    expect(empty.matches, 0);
    expect(empty.countries, 0);

    // Una hora anterior dentro de la ventana y otra fuera de ella.
    const hour = Duration.millisecondsPerHour;
    final now = DateTime.now().millisecondsSinceEpoch;
    final current = now - now % hour;
    final http = HttpClient();
    try {
      final request = await http.putUrl(Uri.parse(
        'http://$_host:$_dbPort/estadisticas.json?ns=$_ns',
      ));
      request.headers.set('Authorization', 'Bearer owner');
      request.write(jsonEncode({
        '${current - hour}': {'choques': 2, 'paises': {'PE': true}},
        '${current - 24 * hour}': {'choques': 99, 'paises': {'JP': true}},
      }));
      final response = await request.close();
      await response.drain<void>();
      expect(response.statusCode, 200);
    } finally {
      http.close();
    }
    final pair = await Future.wait([
      a.requestAndWait(profile: const MatchProfile(country: 'PE')),
      b.requestAndWait(profile: const MatchProfile(country: 'CL')),
    ]);
    final match = pair.first!;
    final total = await c.statistics.load();
    expect(total.matches, 3);
    expect(total.countries, 2, reason: 'Perú se cuenta una vez y Japón queda fuera');

    final denied = throwsA(isA<FirebaseException>());
    await expectLater(c.db.ref('estadisticasContadas/${match.matchId}').get(), denied);
    await expectLater(c.db.ref('estadisticasControl/$current').get(), denied);
    await expectLater(c.db.ref('estadisticas/$current/choques').set(100), denied);
    await expectLater(c.db.ref('estadisticas/$current/paises/GB').set(true), denied);
    await expectLater(
      a.statistics.recordMatch(match.matchId, match.scopeKey, {'PE', 'CL'}),
      denied,
    );
    expect((await c.statistics.load()).matches, 3);
  });

  testWidgets('E3+E6: A y B presionan a la vez, se emparejan entre sí con '
      'intereses comunes y distancia de 500 m', (_) async {
    final results = await Future.wait([
      a.requestAndWait(
        profile: const MatchProfile(
          country: 'PE', city: 'Lima',
          interests: ['musica', 'cine', 'arte'],
          cityGeo: _lima, fineGeo: _surco,
        ),
      ),
      b.requestAndWait(
        profile: const MatchProfile(
          country: 'PE', city: 'Lima',
          interests: ['arte', 'musica', 'comida'],
          cityGeo: _lima, fineGeo: _miraflores,
        ),
      ),
    ]);

    final ra = results[0]!, rb = results[1]!;
    expect(ra.matchId, rb.matchId);
    expect(ra.partnerUid, b.uid);
    expect(rb.partnerUid, a.uid);
    expect(ra.deltaMs, rb.deltaMs);
    expect(ra.sharedInterests.toSet(), {'musica', 'arte'});
    expect(rb.sharedInterests.toSet(), {'musica', 'arte'});
    expect(ra.distanceFine, isTrue);
    expect(ra.distanceKm, closeTo(5.1, 1.0));
    expect(ra.partnerCity, 'Lima');

    // Tras emparejar no quedan intereses ni puntos en la cola.
    final queue = (await a.db.ref('matchmaking/world').get()).value! as Map;
    for (final req in queue.values) {
      expect((req as Map).containsKey('interests'), isFalse);
      expect(req.containsKey('fineGeo'), isFalse);
      expect(req.containsKey('cityGeo'), isFalse);
    }
  });

  testWidgets('E6-04: si solo uno eligió 500 m, se usa la ciudad', (_) async {
    final results = await Future.wait([
      a.requestAndWait(
        profile: const MatchProfile(cityGeo: _lima, fineGeo: _surco),
      ),
      b.requestAndWait(profile: const MatchProfile(cityGeo: _lima)),
    ]);
    expect(results[0]!.distanceFine, isFalse);
    expect(results[0]!.distanceKm, closeTo(0, 0.1));
  });

  testWidgets('E6-02: con dos esperando, gana quien comparte más intereses', (_) async {
    // B y C ya esperan (sembrados directo, sin correr la transacción).
    final now = DateTime.now().millisecondsSinceEpoch;
    await c.db.ref('matchmaking/world/${c.uid}').set({
      'status': 'waiting', 'requestId': 'rc', 'requestedAt': now - 200,
      'interests': ['comida'],
    });
    await b.db.ref('matchmaking/world/${b.uid}').set({
      'status': 'waiting', 'requestId': 'rb', 'requestedAt': now - 3000,
      'interests': ['musica', 'cine'],
    });

    final ra = await a.requestAndWait(
      profile: const MatchProfile(interests: ['musica', 'cine', 'arte']),
    );
    expect(ra!.partnerUid, b.uid, reason: 'B comparte 2; C llegó más cerca pero comparte 0');
    expect(ra.sharedInterests.toSet(), {'musica', 'cine'});
  });

  testWidgets('E7: dentro de la sala solo se emparejan miembros; Mundo no cruza', (_) async {
    final code = await a.rooms.create();
    expect(RoomService.normalize(code), code);
    expect(await b.rooms.join(code.toLowerCase()), code);
    expect(await a.rooms.isActiveMember(code), isTrue);
    expect(await c.rooms.isActiveMember(code), isFalse);

    // C busca en Mundo a la vez que A busca en la sala: no deben emparejarse.
    final cross = await Future.wait([
      a.requestAndWait(room: code, wait: const Duration(seconds: 3)),
      c.requestAndWait(wait: const Duration(seconds: 3)),
    ]);
    expect(cross, [null, null]);
    await a.matchmaking.cancelRequest();
    await c.matchmaking.cancelRequest();

    // C no puede leer la cola de la sala.
    await expectLater(
      c.db.ref('matchmaking/room_$code').get(),
      throwsA(isA<FirebaseException>()),
    );

    // Contador de la sala: B ve a A buscando.
    await a.presence.startSearching(scope: ScopeOption.world, room: code);
    final count = await b.presence
        .watchAvailableCount(scope: ScopeOption.world, room: code)
        .firstWhere((n) => n == 1)
        .timeout(const Duration(seconds: 5));
    expect(count, 1);

    // A y B en la sala sí chocan.
    final inRoom = await Future.wait([
      a.requestAndWait(room: code),
      b.requestAndWait(room: code),
    ]);
    expect(inRoom[0]!.partnerUid, b.uid);
    expect(inRoom[1]!.partnerUid, a.uid);

    // Salir: B pierde acceso.
    await b.rooms.leave(code);
    expect(await b.rooms.isActiveMember(code), isFalse);
  });

  testWidgets('E7-02: código inexistente o mal escrito da error claro', (_) async {
    await expectLater(
      b.rooms.join('ZZZZ'),
      throwsA(isA<RoomException>().having((e) => e.error, 'error', RoomError.notFound)),
    );
    await expectLater(
      b.rooms.join('AB1'),
      throwsA(isA<RoomException>().having((e) => e.error, 'error', RoomError.invalidFormat)),
    );
  });

  group('E8: conectar', () {
    Future<(MatchResult, MatchResult)> chocar() async {
      final results = await Future.wait([a.requestAndWait(), b.requestAndWait()]);
      return (results[0]!, results[1]!);
    }

    Future<String?> leer(_Client quien, String matchId, String de) async =>
        (await quien.db.ref('encuentros/$matchId/conectar/$de').get()).value
            as String?;

    testWidgets('E8-03: con doble aceptación ambos ven el Instagram del otro',
        (_) async {
      final (ra, rb) = await chocar();
      await a.connections.join(ra.matchId, ra.scopeKey);
      await b.connections.join(rb.matchId, rb.scopeKey);

      await a.connections.connect(ra.matchId, 'ana_music');
      final paraA = a.connections
          .watchPartner(ra.matchId, b.uid)
          .firstWhere((h) => h != null)
          .timeout(const Duration(seconds: 5));
      await b.connections.connect(rb.matchId, 'beto.b');

      expect(await paraA, 'beto.b');
      expect(await leer(b, rb.matchId, a.uid), 'ana_music');
    });

    testWidgets('E8-02/03: una intención unilateral no se puede ver', (_) async {
      final (ra, rb) = await chocar();
      await a.connections.join(ra.matchId, ra.scopeKey);
      await b.connections.join(rb.matchId, rb.scopeKey);
      await a.connections.connect(ra.matchId, 'ana_music');

      // B no tocó «Conectar»: las reglas le niegan leer la intención de A.
      await expectLater(
        leer(b, rb.matchId, a.uid),
        throwsA(isA<FirebaseException>()),
      );
    });

    testWidgets('E8: quien no es del encuentro no puede registrarse ni leer',
        (_) async {
      final (ra, rb) = await chocar();
      await a.connections.join(ra.matchId, ra.scopeKey);
      await b.connections.join(rb.matchId, rb.scopeKey);
      await a.connections.connect(ra.matchId, 'ana_music');
      await b.connections.connect(rb.matchId, 'beto.b');

      // C no quedó emparejado en ese encuentro.
      await expectLater(
        c.connections.join(ra.matchId, 'world'),
        throwsA(isA<FirebaseException>()),
      );
      await expectLater(
        c.connections.connect(ra.matchId, 'carla'),
        throwsA(isA<FirebaseException>()),
      );
      await expectLater(
        leer(c, ra.matchId, a.uid),
        throwsA(isA<FirebaseException>()),
      );
    });

    testWidgets('E8-04: al salir se borran la intención y el registro', (_) async {
      final (ra, rb) = await chocar();
      await a.connections.join(ra.matchId, ra.scopeKey);
      await b.connections.join(rb.matchId, rb.scopeKey);
      await a.connections.connect(ra.matchId, 'ana_music');
      await a.connections.leave(ra.matchId);

      // Aunque B acepte después, ya no hay nada de A que ver.
      await b.connections.connect(rb.matchId, 'beto.b');
      expect(await leer(b, rb.matchId, a.uid), isNull);
    });

    testWidgets('E8: las reglas rechazan un usuario con formato inválido',
        (_) async {
      final (ra, _) = await chocar();
      await a.connections.join(ra.matchId, ra.scopeKey);
      await expectLater(
        a.connections.connect(ra.matchId, 'no válido'),
        throwsA(isA<FirebaseException>()),
      );
    });
  });
}
