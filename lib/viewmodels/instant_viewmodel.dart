import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../repositories/encounter_repository.dart';
import '../repositories/user_preferences_repository.dart';
import '../services/camera_service.dart';
import '../services/connection_service.dart';
import '../services/matchmaking_service.dart';
import '../services/photo_service.dart';
import '../services/preferences_service.dart';
import '../services/report_service.dart';

/// Las etapas del instante, en orden.
enum Etapa { preparando, contando, esperando, viendo, destruida }

/// E8: en qué va «Conectar» dentro de este encuentro.
enum Conexion {
  /// Registrándose en el encuentro.
  preparando,

  /// No configuró Instagram: no tiene nada que compartir.
  sinInstagram,

  /// Puede tocar «Conectar».
  disponible,

  /// Ya aceptó; espera a que la otra persona también acepte.
  esperando,

  /// Ambos aceptaron: se ve el Instagram del otro.
  conectados,

  /// No se pudo (sin red, o el encuentro ya no existe). El resto sigue funcionando.
  noDisponible,
}

/// E4: la secuencia del instante después de un choque.
///
///   cuenta 3·2·1 → foto automática → espera la del otro → la ve 5 s → «Destruida»
///
/// La foto del otro se muestra recién después de sacar la propia: nadie elige qué mandar
/// después de ver lo que le llegó.
class InstantViewModel extends ChangeNotifier {
  InstantViewModel({
    required this.match,
    CameraService? camera,
    PhotoService? photos,
    ConnectionService? connections,
    UserPreferencesRepository? preferences,
    this.reports,
    EncounterRepository? encounters,
  }) : _encounters = encounters,
       camera = camera ?? CameraService(),
       _photos = photos ?? PhotoService(),
       _connections = connections ?? ConnectionService(),
       _preferences =
           preferences ?? UserPreferencesRepository(PreferencesService());

  final MatchResult match;
  final CameraService camera;
  final PhotoService _photos;
  final ConnectionService _connections;
  final ReportService? reports;
  final UserPreferencesRepository _preferences;

  /// E10: para anotar en la bitácora que la foto se vio (la foto no se guarda).
  final EncounterRepository? _encounters;

  Etapa etapa = Etapa.preparando;

  /// Lo que muestra el número grande: 3·2·1 al contar, 5…1 al ver la foto.
  int segundos = 0;

  /// La foto del otro. Vive solo en memoria y se suelta al destruirse.
  Uint8List? fotoDelOtro;

  /// Si la otra persona no mandó foto a tiempo.
  bool sinFotoDelOtro = false;

  /// E8: estado de «Conectar» y, si ambos aceptaron, el Instagram del otro.
  Conexion conexion = Conexion.preparando;
  String? instagramDelOtro;
  String? _miInstagram;
  bool reportando = false;

  StreamSubscription<Uint8List>? _escucha;
  StreamSubscription<String?>? _escuchaConexion;
  Future<void>? _registro;
  bool _terminado = false;

  Future<void> iniciar() async {
    // E8: en paralelo a la foto, me registro en el encuentro para poder conectar.
    unawaited(prepararConexion());

    // Escuchar desde ya: la foto del otro puede llegar antes de que termine nuestra cuenta.
    _escucha = _photos.escuchar(match.matchId, match.partnerUid).listen(
      (jpg) {
        if (_terminado) return;
        debugPrint('Instante: llegó la foto del otro (${jpg.length} bytes)');
        fotoDelOtro = jpg;
      },
      onError: (Object error) =>
          debugPrint('Instante: error al escuchar: $error'),
    );

    // 1. Cámara + cuenta 3·2·1 + foto.
    final camaraLista = await camera.encender();
    if (_terminado) {
      await camera.apagar();
      return;
    }
    if (camaraLista) {
      etapa = Etapa.contando;
      for (segundos = 3; segundos > 0; segundos--) {
        notifyListeners();
        await Future<void>.delayed(const Duration(seconds: 1));
        if (_terminado) return;
      }
      try {
        final foto = await camera.sacarFoto();
        if (_terminado) return;
        await _photos.enviar(match.matchId, foto);
        if (_terminado) {
          await _borrarMiFoto();
          return;
        }
        debugPrint('Instante: foto enviada (${foto.length} bytes)');
      } catch (error) {
        debugPrint('No se pudo enviar la foto: $error');
      }
      await camera.apagar();
    }
    if (_terminado) return;

    // 2. Esperar la foto del otro (hasta 20 s: en algunos teléfonos la cámara tarda en abrir).
    etapa = Etapa.esperando;
    notifyListeners();
    for (var i = 0; i < 40 && fotoDelOtro == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (_terminado) return;
    }
    if (fotoDelOtro == null) {
      sinFotoDelOtro = true;
      return _destruir();
    }

    // 3. Verla 5 segundos.
    etapa = Etapa.viendo;
    unawaited(_anotarFotoVista());
    for (segundos = 5; segundos > 0; segundos--) {
      notifyListeners();
      await Future<void>.delayed(const Duration(seconds: 1));
      if (_terminado) return;
    }
    await _destruir();
  }

  Future<void> _anotarFotoVista() async {
    try {
      await _encounters?.markPhotoSeen(match.matchId);
    } catch (error) {
      debugPrint('No se pudo actualizar la bitácora: $error');
    }
  }

  /// 4. La foto desaparece: de la pantalla, de la memoria y de Firebase.
  Future<void> _destruir() async {
    _soltarFoto();
    etapa = Etapa.destruida;
    notifyListeners();
    await _escucha?.cancel();
    await _borrarMiFoto();
  }

  Future<void> _registrarParticipante() =>
      _registro ??= _connections.join(match.matchId, match.scopeKey);

  /// E8: me registro en el encuentro y veo si tengo un Instagram para compartir.
  Future<void> prepararConexion() async {
    try {
      await _registrarParticipante();
      _miInstagram = await _preferences.loadInstagram();
      _cambiarConexion(
        _miInstagram == null ? Conexion.sinInstagram : Conexion.disponible,
      );
    } catch (error) {
      debugPrint('Conectar: no se pudo registrar el encuentro: $error');
      _cambiarConexion(Conexion.noDisponible);
    }
  }

  /// E8-02: la intención queda ligada solo a este encuentro. La otra persona no se
  /// entera a menos que ella también acepte (E8-03, lo garantizan las reglas).
  Future<void> conectar() async {
    final instagram = _miInstagram;
    if (_terminado || conexion != Conexion.disponible || instagram == null) {
      return;
    }
    _cambiarConexion(Conexion.esperando);
    try {
      await _connections.connect(match.matchId, instagram);
      if (_terminado) return;
      _escuchaConexion = _connections
          .watchPartner(match.matchId, match.partnerUid)
          .listen(
            (suyo) {
              if (_terminado || suyo == null) return;
              instagramDelOtro = suyo;
              _cambiarConexion(Conexion.conectados);
            },
            onError: (Object error) {
              debugPrint('Conectar: error al escuchar: $error');
              _cambiarConexion(Conexion.noDisponible);
            },
          );
    } catch (error) {
      debugPrint('Conectar: no se pudo enviar: $error');
      _cambiarConexion(Conexion.noDisponible);
    }
  }

  void _cambiarConexion(Conexion nueva) {
    if (_terminado) return;
    conexion = nueva;
    notifyListeners();
  }

  /// E8-04: al salir, la intención y el registro se borran; nada queda activo.
  Future<void> _salirDeConexion() async {
    try {
      await _registro;
      await _connections.leave(match.matchId);
    } catch (error) {
      debugPrint('Conectar: no se pudo limpiar: $error');
    }
  }

  Future<bool> reportar() async {
    if (_terminado) return false;
    reportando = true;
    _detenerInstante();
    notifyListeners();
    try {
      await _enviarReporte().timeout(const Duration(seconds: 8));
      return true;
    } catch (error) {
      debugPrint('No se pudo confirmar el reporte: $error');
      return false;
    }
  }

  Future<void> _enviarReporte() async {
    await _registrarParticipante();
    await (reports ?? ReportService()).report(match.matchId, match.partnerUid);
  }

  void _soltarFoto() {
    final foto = fotoDelOtro;
    fotoDelOtro = null;
    if (foto != null) unawaited(MemoryImage(foto).evict());
  }

  Future<void> _borrarMiFoto() async {
    try {
      await _photos.borrarMia(match.matchId);
    } catch (error) {
      debugPrint('No se pudo borrar la foto: $error');
    }
  }

  void _detenerInstante() {
    if (_terminado) return;
    _terminado = true;
    _soltarFoto();
    instagramDelOtro = null;
    unawaited(_escucha?.cancel());
    unawaited(_escuchaConexion?.cancel());
    unawaited(camera.apagar());
    unawaited(_borrarMiFoto());
  }

  @override
  void dispose() {
    _detenerInstante();
    unawaited(_salirDeConexion());
    super.dispose();
  }
}
