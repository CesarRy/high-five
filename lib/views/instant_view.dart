import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app_theme.dart';
import '../models/instagram_handle.dart';
import '../repositories/encounter_repository.dart';
import '../services/affinity.dart';
import '../services/matchmaking_service.dart';
import '../viewmodels/instant_viewmodel.dart';

/// E4: la pantalla del instante. Dibuja la etapa en la que está el [InstantViewModel].
class InstantView extends StatefulWidget {
  const InstantView({super.key, required this.match, this.viewModel});

  final MatchResult match;
  final InstantViewModel? viewModel;

  @override
  State<InstantView> createState() => _InstantViewState();
}

class _InstantViewState extends State<InstantView> {
  late final _vm =
      widget.viewModel ??
      InstantViewModel(
        match: widget.match,
        encounters: EncounterRepository.instance,
      );

  @override
  void initState() {
    super.initState();
    _vm.iniciar();
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  Future<void> _confirmarReporte() async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('¿Reportar este encuentro?'),
        content: const Text(
          'Se cerrará el encuentro y dejarás de emparejarte con esta sesión.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Reportar'),
          ),
        ],
      ),
    );
    if (!mounted || confirmado != true) return;

    final enviado = await _vm.reportar();
    if (!mounted) return;
    Navigator.pop(
      context,
      enviado
          ? 'Reporte enviado. Ya no volverán a emparejarse.'
          : 'Encuentro cerrado. No se pudo confirmar el reporte.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) => PopScope<String>(
        canPop: !_vm.reportando,
        child: Scaffold(
          backgroundColor: Colores.fondo,
          body: _vm.reportando
              ? const Center(child: Text('Cerrando el encuentro…'))
              : switch (_vm.etapa) {
                  Etapa.preparando => const Center(
                    child: CircularProgressIndicator(color: Colores.choque),
                  ),
                  Etapa.contando => _Contando(_vm),
                  Etapa.esperando => Center(
                    child: Text(
                      'Esperando su foto…',
                      style: Tipos.texto(17, color: Colores.textoSecundario),
                    ),
                  ),
                  Etapa.viendo => _Viendo(_vm),
                  Etapa.destruida => _Destruida(_vm),
                },
          bottomNavigationBar: _vm.reportando
              ? null
              : SafeArea(
                  top: false,
                  child: Center(
                    heightFactor: 1,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: Colores.aviso,
                      ),
                      onPressed: _confirmarReporte,
                      icon: const Icon(LucideIcons.flag, size: 16),
                      label: const Text('Reportar'),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// La cámara selfie a pantalla completa con el 3·2·1 encima.
class _Contando extends StatelessWidget {
  const _Contando(this.vm);

  final InstantViewModel vm;

  @override
  Widget build(BuildContext context) {
    final controller = vm.camera.controller!;
    final tamano = controller.value.previewSize!;
    return Stack(
      fit: StackFit.expand,
      children: [
        // «cover»: llena la pantalla sin estirar la imagen (se recortan los bordes).
        FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: tamano.height,
            height: tamano.width,
            child: CameraPreview(controller),
          ),
        ),
        Center(
          child: Text(
            '${vm.segundos}',
            style: Tipos.titulo(150).copyWith(
              shadows: const [Shadow(blurRadius: 30, color: Colors.black54)],
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              [
                '¡High five! · ${vm.match.deltaMs} ms',
                if (vm.match.distanceKm case final km?)
                  Affinity.formatDistance(km, fine: vm.match.distanceFine),
              ].join(' · '),
              style: Tipos.texto(16, peso: FontWeight.w600),
            ),
          ),
        ),
      ],
    );
  }
}

/// La foto del otro durante 5 segundos, con la barra que se va vaciando.
class _Viendo extends StatelessWidget {
  const _Viendo(this.vm);

  final InstantViewModel vm;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.memory(vm.fotoDelOtro!, fit: BoxFit.cover, gaplessPlayback: true),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                LinearProgressIndicator(
                  value: vm.segundos / 5,
                  minHeight: 3,
                  color: Colores.texto,
                  backgroundColor: Colores.texto.withValues(alpha: 0.25),
                ),
                const SizedBox(height: 12),
                Text('${vm.segundos} s', style: Tipos.mono(15)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// El final: la foto ya no existe.
class _Destruida extends StatelessWidget {
  const _Destruida(this.vm);

  final InstantViewModel vm;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Spacer(),
            Text('Destruida.', style: Tipos.titulo(44)),
            if (vm.sinFotoDelOtro) ...[
              const SizedBox(height: 10),
              Text(
                'No llegó su foto.',
                style: Tipos.texto(16, color: Colores.textoSecundario),
              ),
            ],
            const Spacer(),
            _Conectar(vm),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Volver'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// E8: «Conectar». Si ambos aceptan, cada uno ve el Instagram del otro.
/// Si solo uno acepta, nadie ve nada ni recibe una señal de rechazo.
class _Conectar extends StatelessWidget {
  const _Conectar(this.vm);

  final InstantViewModel vm;

  @override
  Widget build(BuildContext context) {
    final nota = Tipos.texto(14, color: Colores.textoSecundario);
    return switch (vm.conexion) {
      Conexion.preparando => const SizedBox.shrink(),
      Conexion.sinInstagram => Text(
        'Agrega tu Instagram en tu perfil para poder conectar.',
        textAlign: TextAlign.center,
        style: nota,
      ),
      Conexion.disponible => Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colores.choque,
                side: const BorderSide(color: Colores.choque),
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: vm.conectar,
              icon: const Icon(LucideIcons.userPlus, size: 18),
              label: const Text('Conectar'),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Solo verán sus Instagram si los dos tocan «Conectar».',
            textAlign: TextAlign.center,
            style: Tipos.texto(12, color: Colores.textoTenue),
          ),
        ],
      ),
      Conexion.esperando => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colores.choque,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              'Si también toca «Conectar», verás su Instagram aquí.',
              style: nota,
            ),
          ),
        ],
      ),
      Conexion.conectados => Column(
        children: [
          Text(
            '¡Conectaron!',
            style: Tipos.texto(
              16,
              color: Colores.choque,
              peso: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          SelectableText(
            InstagramHandle.display(vm.instagramDelOtro!),
            style: Tipos.mono(20),
          ),
        ],
      ),
      Conexion.noDisponible => Text(
        'No se pudo conectar en este encuentro.',
        textAlign: TextAlign.center,
        style: nota,
      ),
    };
  }
}
