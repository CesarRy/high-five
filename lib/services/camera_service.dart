import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';

/// E4: la cámara del instante. Enciende la frontal (selfie), saca una foto y se apaga.
class CameraService {
  CameraController? controller;

  /// Enciende la cámara frontal. Devuelve `false` si el teléfono no tiene cámara
  /// o si la persona no dio permiso.
  Future<bool> encender() async {
    try {
      final camaras = await availableCameras();
      if (camaras.isEmpty) return false;
      final frontal = camaras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => camaras.first,
      );
      // Resolución media: la foto pesa ~50–100 KB, suficiente para verla 5 segundos.
      controller = CameraController(
        frontal,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller!.initialize();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Saca la foto y la devuelve como bytes JPEG (en memoria, nunca en la galería).
  Future<Uint8List> sacarFoto() async {
    final archivo = await controller!.takePicture();
    try {
      return await archivo.readAsBytes();
    } finally {
      await File(archivo.path).delete();
    }
  }

  Future<void> apagar() async {
    final active = controller;
    controller = null;
    await active?.dispose();
  }
}
