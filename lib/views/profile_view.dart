import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:high_five/app_theme.dart';
import 'package:high_five/models/instagram_handle.dart';
import 'package:high_five/models/interest.dart';
import 'package:high_five/models/location_precision.dart';
import 'package:high_five/repositories/user_preferences_repository.dart';
import 'package:high_five/services/preferences_service.dart';
import 'package:high_five/viewmodels/profile_viewmodel.dart';

class ProfileView extends StatefulWidget {
  const ProfileView({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  late final ProfileViewModel _vm = ProfileViewModel(
    UserPreferencesRepository(PreferencesService()),
  );

  @override
  void initState() {
    super.initState();
    _vm.load();
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colores.fondo,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          tooltip: 'Volver',
          onPressed: widget.onBack ?? () => Navigator.of(context).maybePop(),
          icon: const Icon(LucideIcons.arrowLeft, color: Colores.texto),
        ),
      ),
      body: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) {
          if (_vm.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Row(
                children: [
                  const Icon(
                    LucideIcons.eyeOff,
                    size: 16,
                    color: Colores.senal,
                  ),
                  const SizedBox(width: 8),
                  Text('PERFIL INVISIBLE', style: Tipos.rotulo()),
                ],
              ),
              const SizedBox(height: 12),
              Text('Lo que te gusta', style: Tipos.titulo(34)),
              const SizedBox(height: 8),
              Text(
                'Nadie ve esta lista. Solo se muestran los que tengas en común '
                'con quien choques.',
                style: Tipos.texto(13, color: Colores.textoSecundario),
              ),
              const SizedBox(height: 18),
              _InterestsGrid(vm: _vm),
              const SizedBox(height: 16),
              _SelectionCount(selected: _vm.interests.length),
              if (_vm.errorMessage != null) ...[
                const SizedBox(height: 10),
                Text(
                  _vm.errorMessage!,
                  style: Tipos.texto(13, color: Colores.aviso),
                ),
              ],
              const SizedBox(height: 24),
              _SocialAccountCard(vm: _vm),
              const SizedBox(height: 12),
              _LocationPrivacyCard(
                precision: _vm.precision,
                onChanged: _vm.setPrecision,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _InterestsGrid extends StatelessWidget {
  const _InterestsGrid({required this.vm});

  final ProfileViewModel vm;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 171 / 52,
      children: [
        for (final interest in Interest.values)
          _InterestOption(
            label: interest.label,
            icon: interest.icon,
            selected: vm.isSelected(interest),
            enabled: vm.isSelected(interest) || !vm.isFull,
            onTap: () => vm.toggle(interest),
          ),
      ],
    );
  }
}

class _InterestOption extends StatelessWidget {
  const _InterestOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? Colores.fondo : Colores.texto;

    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: enabled ? 1 : 0.45,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: selected ? Colores.senal : Colores.superficieBaja,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? Colores.senal : Colores.linea,
                width: 1.5,
              ),
            ),
            child: Row(
              children: [
                Icon(icon, size: 20, color: foreground),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    style: Tipos.texto(
                      14,
                      color: foreground,
                      peso: FontWeight.w600,
                    ),
                  ),
                ),
                if (selected)
                  Icon(LucideIcons.check, size: 16, color: foreground),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SelectionCount extends StatelessWidget {
  const _SelectionCount({required this.selected});

  final int selected;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var index = 0; index < Interest.max; index++) ...[
          if (index > 0) const SizedBox(width: 4),
          Expanded(
            child: Container(
              height: 4,
              decoration: BoxDecoration(
                color: index < selected ? Colores.senal : Colores.linea,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ],
        const SizedBox(width: 12),
        Text(
          '$selected de ${Interest.max}',
          style: Tipos.mono(13, color: Colores.textoSecundario),
        ),
      ],
    );
  }
}

/// E8-01: Instagram opcional. Se edita en un diálogo y se guarda solo en el teléfono.
class _SocialAccountCard extends StatelessWidget {
  const _SocialAccountCard({required this.vm});

  final ProfileViewModel vm;

  Future<void> _edit(BuildContext context) async {
    final result = await showDialog<_InstagramEdit>(
      context: context,
      builder: (_) => _InstagramDialog(initial: vm.instagram),
    );
    if (result == null) return;
    await vm.setInstagram(result.handle);
  }

  @override
  Widget build(BuildContext context) {
    final handle = vm.instagram;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colores.superficieBaja,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colores.linea),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Tu red',
                  style: Tipos.texto(14, peso: FontWeight.w600),
                ),
              ),
              Text(
                'opcional',
                style: Tipos.texto(12, color: Colores.textoTenue),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                height: 46,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colores.superficieAlta,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colores.lineaFuerte),
                ),
                child: Text('Instagram', style: Tipos.texto(13)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Material(
                  color: Colores.fondo,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: Colores.lineaFuerte),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _edit(context),
                    child: Container(
                      height: 46,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              handle == null
                                  ? '@tu_usuario'
                                  : InstagramHandle.display(handle),
                              overflow: TextOverflow.ellipsis,
                              style: Tipos.mono(
                                14,
                                color: handle == null
                                    ? Colores.textoTenue
                                    : Colores.texto,
                              ),
                            ),
                          ),
                          Icon(
                            handle == null ? LucideIcons.plus : LucideIcons.pencil,
                            size: 16,
                            color: Colores.textoSecundario,
                            semanticLabel: handle == null
                                ? 'Agregar Instagram'
                                : 'Editar Instagram',
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Solo la ve quien también toque «Conectar» en el mismo encuentro.',
            style: Tipos.texto(12, color: Colores.textoTenue),
          ),
        ],
      ),
    );
  }
}

/// Lo que devuelve el diálogo: el texto nuevo, o `null` para borrar.
class _InstagramEdit {
  const _InstagramEdit(this.handle);

  final String? handle;
}

class _InstagramDialog extends StatefulWidget {
  const _InstagramDialog({required this.initial});

  final String? initial;

  @override
  State<_InstagramDialog> createState() => _InstagramDialogState();
}

class _InstagramDialogState extends State<_InstagramDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _controller = TextEditingController(
    text: widget.initial == null ? '' : InstagramHandle.display(widget.initial!),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(_InstagramEdit(_controller.text));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tu Instagram'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          autocorrect: false,
          enableSuggestions: false,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(hintText: '@tu_usuario'),
          validator: (value) => InstagramHandle.validate(value ?? ''),
          onFieldSubmitted: (_) => _save(),
        ),
      ),
      actions: [
        if (widget.initial != null)
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(const _InstagramEdit(null)),
            child: const Text('Quitar'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          // El tema hace los FilledButton de ancho completo; en un diálogo, no.
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: _save,
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

class _LocationPrivacyCard extends StatelessWidget {
  const _LocationPrivacyCard({
    required this.precision,
    required this.onChanged,
  });

  final LocationPrecision precision;
  final ValueChanged<LocationPrecision> onChanged;

  @override
  Widget build(BuildContext context) {
    final fine = precision == LocationPrecision.fine;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colores.superficieBaja,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colores.linea),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('En su mapa', style: Tipos.texto(14, peso: FontWeight.w600)),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colores.fondo,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colores.lineaFuerte),
            ),
            child: Row(
              children: [
                _LocationOption(
                  icon: LucideIcons.building2,
                  label: 'Tu ciudad',
                  selected: !fine,
                  onTap: () => onChanged(LocationPrecision.city),
                ),
                _LocationOption(
                  icon: LucideIcons.locateFixed,
                  label: '500 m',
                  selected: fine,
                  onTap: () => onChanged(LocationPrecision.fine),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            fine
                ? 'Un cuadro de ~500 m, nunca tu punto exacto. Solo se usa si '
                      'la otra persona también eligió 500 m; si no, se usa tu ciudad.'
                : 'El centro de tu ciudad, nunca dónde estás.',
            style: Tipos.texto(13, color: Colores.textoSecundario),
          ),
        ],
      ),
    );
  }
}

class _LocationOption extends StatelessWidget {
  const _LocationOption({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? Colores.fondo : Colores.textoSecundario;

    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: 40,
            decoration: BoxDecoration(
              color: selected ? Colores.texto : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 16, color: foreground),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: Tipos.texto(
                    13,
                    color: foreground,
                    peso: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
