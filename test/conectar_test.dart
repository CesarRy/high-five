import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:high_five/models/instagram_handle.dart';
import 'package:high_five/repositories/user_preferences_repository.dart';
import 'package:high_five/services/connection_service.dart';
import 'package:high_five/services/matchmaking_service.dart';
import 'package:high_five/services/photo_service.dart';
import 'package:high_five/services/preferences_service.dart';
import 'package:high_five/viewmodels/instant_viewmodel.dart';
import 'package:high_five/viewmodels/profile_viewmodel.dart';

/// Preferencias en memoria: solo importa el Instagram.
class _FakePreferences implements PreferencesService {
  String? instagram;

  @override
  Future<String?> loadInstagramValue() async => instagram;
  @override
  Future<void> saveInstagramValue(String? v) async => instagram = v;
  @override
  Future<List<String>> loadInterestValues() async => const [];
  @override
  Future<void> saveInterestValues(List<String> v) async {}
  @override
  Future<String?> loadPrecisionValue() async => null;
  @override
  Future<void> savePrecisionValue(String v) async {}
  @override
  Future<String?> loadRoomValue() async => null;
  @override
  Future<void> saveRoomValue(String? v) async {}
  @override
  Future<String?> loadScopeValue() async => null;
  @override
  Future<void> saveScopeValue(String v) async {}
}

/// El encuentro en Firebase, simulado. `partner` emite lo que dejan ver las reglas.
class _FakeConnections implements ConnectionService {
  final partner = StreamController<String?>();
  final calls = <String>[];
  bool failJoin = false;

  @override
  Future<void> join(String matchId, String scopeKey) async {
    calls.add('join $matchId $scopeKey');
    if (failJoin) throw StateError('sin red');
  }

  @override
  Future<void> connect(String matchId, String instagram) async =>
      calls.add('connect $matchId $instagram');

  @override
  Stream<String?> watchPartner(String matchId, String partnerUid) {
    calls.add('watch $matchId $partnerUid');
    return partner.stream;
  }

  @override
  Future<void> leave(String matchId) async => calls.add('leave $matchId');
}

class _FakePhotos implements PhotoService {
  @override
  Future<void> enviar(String matchId, Uint8List jpg) async {}
  @override
  Stream<Uint8List> escuchar(String matchId, String partnerUid) =>
      const Stream.empty();
  @override
  Future<void> borrarMia(String matchId) async {}
}

const _match = MatchResult(
  matchId: 'r1_r2',
  partnerUid: 'otra',
  deltaMs: 120,
  scopeKey: 'world',
);

void main() {
  group('E8-01 · usuario de Instagram', () {
    test('acepta usuarios válidos y los normaliza sin «@» y en minúsculas', () {
      expect(InstagramHandle.normalize('@Ana_Music'), 'ana_music');
      expect(InstagramHandle.normalize('  juan.perez99 '), 'juan.perez99');
      expect(InstagramHandle.normalize('a' * 30), 'a' * 30);
    });

    test('rechaza formatos que Instagram no permite', () {
      for (final invalido in [
        '',
        '@',
        'con espacio',
        'acentuá',
        'guion-medio',
        '.empieza',
        'termina.',
        'dos..puntos',
        'a' * 31,
      ]) {
        expect(InstagramHandle.normalize(invalido), isNull, reason: invalido);
        expect(InstagramHandle.validate(invalido), isNotNull, reason: invalido);
      }
    });

    test('se muestra siempre con «@»', () {
      expect(InstagramHandle.display('ana_music'), '@ana_music');
    });
  });

  group('E8-01 · perfil', () {
    late _FakePreferences prefs;
    late ProfileViewModel vm;

    setUp(() async {
      prefs = _FakePreferences();
      vm = ProfileViewModel(UserPreferencesRepository(prefs));
      await vm.load();
    });

    test('es opcional: sin configurar no hay Instagram', () {
      expect(vm.instagram, isNull);
    });

    test('guarda el usuario normalizado solo en el teléfono', () async {
      expect(await vm.setInstagram('@Ana_Music'), isTrue);
      expect(vm.instagram, 'ana_music');
      expect(prefs.instagram, 'ana_music');
    });

    test('no guarda un formato inválido y muestra el error', () async {
      await vm.setInstagram('ana_music');
      expect(await vm.setInstagram('no válido'), isFalse);
      expect(vm.instagram, 'ana_music');
      expect(prefs.instagram, 'ana_music');
      expect(vm.errorMessage, isNotNull);
    });

    test('se puede editar y eliminar', () async {
      await vm.setInstagram('ana_music');
      await vm.setInstagram('ana.nueva');
      expect(prefs.instagram, 'ana.nueva');

      expect(await vm.setInstagram(null), isTrue);
      expect(vm.instagram, isNull);
      expect(prefs.instagram, isNull);
    });

    test('ignora un valor guardado que no sea válido', () async {
      prefs.instagram = 'roto con espacios';
      await vm.load();
      expect(vm.instagram, isNull);
    });
  });

  group('E8-02/03/04 · Conectar en el encuentro', () {
    late _FakePreferences prefs;
    late _FakeConnections connections;

    InstantViewModel crear() => InstantViewModel(
      match: _match,
      photos: _FakePhotos(),
      connections: connections,
      preferences: UserPreferencesRepository(prefs),
    );

    setUp(() {
      prefs = _FakePreferences()..instagram = 'ana_music';
      connections = _FakeConnections();
    });

    test('se registra en el encuentro con la cola donde se emparejó', () async {
      final vm = crear();
      await vm.prepararConexion();
      expect(connections.calls, ['join r1_r2 world']);
      expect(vm.conexion, Conexion.disponible);
      vm.dispose();
    });

    test('sin Instagram no se puede conectar', () async {
      prefs.instagram = null;
      final vm = crear();
      await vm.prepararConexion();
      expect(vm.conexion, Conexion.sinInstagram);

      await vm.conectar();
      expect(connections.calls, isNot(contains(startsWith('connect'))));
      vm.dispose();
    });

    test('si falla el registro, se informa y no se intenta conectar', () async {
      connections.failJoin = true;
      final vm = crear();
      await vm.prepararConexion();
      expect(vm.conexion, Conexion.noDisponible);

      await vm.conectar();
      expect(connections.calls, isNot(contains(startsWith('connect'))));
      vm.dispose();
    });

    test('una intención unilateral queda esperando y no revela nada', () async {
      final vm = crear();
      await vm.prepararConexion();
      await vm.conectar();

      expect(connections.calls, [
        'join r1_r2 world',
        'connect r1_r2 ana_music',
        'watch r1_r2 otra',
      ]);
      connections.partner.add(null); // la otra persona todavía no aceptó
      await pumpEventQueue();
      expect(vm.conexion, Conexion.esperando);
      expect(vm.instagramDelOtro, isNull);
      vm.dispose();
    });

    test('con doble aceptación se revela el Instagram del otro', () async {
      final vm = crear();
      await vm.prepararConexion();
      await vm.conectar();

      connections.partner.add('otra.persona');
      await pumpEventQueue();
      expect(vm.conexion, Conexion.conectados);
      expect(vm.instagramDelOtro, 'otra.persona');
      vm.dispose();
    });

    test('tocar «Conectar» dos veces no envía dos intenciones', () async {
      final vm = crear();
      await vm.prepararConexion();
      await Future.wait([vm.conectar(), vm.conectar()]);
      expect(
        connections.calls.where((c) => c.startsWith('connect')),
        hasLength(1),
      );
      vm.dispose();
    });

    test('al cerrar el encuentro se limpia todo', () async {
      final vm = crear();
      await vm.prepararConexion();
      await vm.conectar();
      connections.partner.add('otra.persona');
      await pumpEventQueue();

      vm.dispose();
      await pumpEventQueue();
      expect(connections.calls.last, 'leave r1_r2');
      expect(vm.instagramDelOtro, isNull);
    });

    test('si se cierra antes de conectar, igual se borra el registro', () async {
      final vm = crear();
      await vm.prepararConexion();
      vm.dispose();
      await pumpEventQueue();
      expect(connections.calls, ['join r1_r2 world', 'leave r1_r2']);
    });
  });
}
