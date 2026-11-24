import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:high_five/app_theme.dart';
import 'package:high_five/viewmodels/room_viewmodel.dart';

/// E7: panel de Sala. Sin sala: crear o entrar con código. Con sala: código y salir.
class RoomSheet extends StatefulWidget {
  const RoomSheet({super.key, required this.vm});

  final RoomViewModel vm;

  @override
  State<RoomSheet> createState() => _RoomSheetState();
}

class _RoomSheetState extends State<RoomSheet> {
  final _codeController = TextEditingController();

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final ok = await widget.vm.join(_codeController.text);
    if (ok && mounted) Navigator.of(context).pop();
  }

  Future<void> _create() async {
    await widget.vm.create();
  }

  Future<void> _leave() async {
    await widget.vm.leave();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _copy(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Código $code copiado')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Sube el panel cuando aparece el teclado.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: ListenableBuilder(
            listenable: widget.vm,
            builder: (context, _) {
              final vm = widget.vm;
              final code = vm.code;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
                    child: Text(
                      'Sala',
                      style: Tipos.titulo(26).copyWith(letterSpacing: -0.5),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 18),
                    child: Text(
                      code == null
                          ? 'Choca solo con quienes tengan el mismo código.'
                          : 'Solo chocas con personas de esta sala.',
                      style: Tipos.texto(14, color: Colores.textoSecundario),
                    ),
                  ),
                  if (code != null)
                    ..._currentRoom(code, vm)
                  else
                    ..._noRoom(vm),
                  if (vm.errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      vm.errorMessage!,
                      textAlign: TextAlign.center,
                      style: Tipos.texto(13, color: Colores.aviso),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _currentRoom(String code, RoomViewModel vm) => [
    Container(
      padding: const EdgeInsets.symmetric(vertical: 18),
      decoration: BoxDecoration(
        color: Colores.superficieAlta,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colores.senal, width: 1.5),
      ),
      child: Column(
        children: [
          Text('CÓDIGO', style: Tipos.rotulo()),
          const SizedBox(height: 6),
          Semantics(
            label: 'Código de sala ${code.split('').join(' ')}',
            child: Text(
              code,
              style: Tipos.mono(44).copyWith(letterSpacing: 10),
            ),
          ),
        ],
      ),
    ),
    const SizedBox(height: 12),
    OutlinedButton.icon(
      onPressed: () => _copy(code),
      icon: const Icon(LucideIcons.copy, size: 16),
      label: const Text('Copiar código'),
    ),
    const SizedBox(height: 8),
    TextButton(
      onPressed: vm.isBusy ? null : _leave,
      child: const Text('Salir de la sala'),
    ),
  ];

  List<Widget> _noRoom(RoomViewModel vm) => [
    FilledButton.icon(
      onPressed: vm.isBusy ? null : _create,
      icon: const Icon(LucideIcons.plus, size: 18),
      label: const Text('Crear sala'),
    ),
    const SizedBox(height: 18),
    Row(
      children: [
        const Expanded(child: Divider(color: Colores.linea)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            'o entra con un código',
            style: Tipos.texto(12, color: Colores.textoTenue),
          ),
        ),
        const Expanded(child: Divider(color: Colores.linea)),
      ],
    ),
    const SizedBox(height: 14),
    Row(
      children: [
        Expanded(
          child: TextField(
            controller: _codeController,
            maxLength: 4,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            enableSuggestions: false,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[a-zA-Z]')),
              TextInputFormatter.withFunction(
                (_, value) => value.copyWith(text: value.text.toUpperCase()),
              ),
            ],
            style: Tipos.mono(22).copyWith(letterSpacing: 6),
            decoration: const InputDecoration(
              hintText: 'ABCD',
              counterText: '',
            ),
            onSubmitted: (_) => _join(),
          ),
        ),
        const SizedBox(width: 10),
        ListenableBuilder(
          listenable: _codeController,
          builder: (context, _) => FilledButton(
            // El tema usa ancho completo (Size.fromHeight); dentro de una Row
            // eso es ancho infinito y el panel no se dibuja.
            style: FilledButton.styleFrom(minimumSize: const Size(96, 56)),
            onPressed: vm.isBusy || _codeController.text.length != 4
                ? null
                : _join,
            child: const Text('Entrar'),
          ),
        ),
      ],
    ),
  ];
}
