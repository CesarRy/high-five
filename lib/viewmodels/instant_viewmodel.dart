import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/camera_service.dart';
import '../services/matchmaking_service.dart';
import '../services/photo_service.dart';

/// Las etapas del instante, en orden.
enum Etapa { preparando, contando, esperando, viendo, destruida }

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
  }) : camera = camera ?? CameraService(),
       _photos = photos ?? PhotoService();

  final MatchResult match;
  final CameraService camera;
  final PhotoService _photos;

  Etapa etapa = Etapa.preparando;

  /// Lo que muestra el número grande: 3·2·1 al contar, 5…1 al ver la foto.
  int segundos = 0;

  /// La foto del otro. Vive solo en memoria y se suelta al destruirse.
  Uint8List? fotoDelOtro;

  /// Si la otra persona no mandó foto a tiempo.
  bool sinFotoDelOtro = false;

  StreamSubscription<Uint8List>? _escucha;
  bool _terminado = false;

  Future<void> iniciar() async {
    // Escuchar desde ya: la foto del otro puede llegar antes de que termine nuestra cuenta.
    _escucha = _photos
        .escuchar(match.matchId, match.partnerUid)
        .listen(
          (jpg) {
            debugPrint('Instante: llegó la foto del otro (${jpg.length} bytes)');
            fotoDelOtro = jpg;
          },
          onError: (Object error) => debugPrint('Instante: error al escuchar: $error'),
        );

    // 1. Cámara + cuenta 3·2·1 + foto.
    if (await camera.encender()) {
      etapa = Etapa.contando;
      for (segundos = 3; segundos > 0; segundos--) {
        notifyListeners();
        await Future<void>.delayed(const Duration(seconds: 1));
        if (_terminado) return;
      }
      try {
        final foto = await camera.sacarFoto();
        await _photos.enviar(match.matchId, foto);
        debugPrint('Instante: foto enviada (${foto.length} bytes)');
      } catch (error) {
        debugPrint('No se pudo enviar la foto: $error');
      }
      await camera.apagar();
    }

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
    for (segundos = 5; segundos > 0; segundos--) {
      notifyListeners();
      await Future<void>.delayed(const Duration(seconds: 1));
      if (_terminado) return;
    }
    await _destruir();
  }

  /// 4. La foto desaparece: de la pantalla, de la memoria y de Firebase.
  Future<void> _destruir() async {
    fotoDelOtro = null;
    etapa = Etapa.destruida;
    notifyListeners();
    await _photos.borrarMia(match.matchId);
  }

  @override
  void dispose() {
    _terminado = true;
    fotoDelOtro = null;
    _escucha?.cancel();
    camera.apagar();
    // Si se sale antes de tiempo, igual se borra la foto propia.
    unawaited(_photos.borrarMia(match.matchId));
    super.dispose();
  }
}
