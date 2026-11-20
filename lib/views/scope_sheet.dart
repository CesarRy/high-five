import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:high_five/app_theme.dart';
import 'package:high_five/models/scope_option.dart';

class ScopeSheet extends StatelessWidget {
  const ScopeSheet({
    super.key,
    this.selectedOption = ScopeOption.world,
    this.onSelected,
  });

  final ScopeOption selectedOption;

  final Future<void> Function(ScopeOption)? onSelected;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 18),
              child: Text(
                '¿Con quién?',
                style: Tipos.titulo(26).copyWith(letterSpacing: -0.5),
              ),
            ),
            _ScopeOptionTile(
              option: ScopeOption.world,
              title: 'Mundo',
              subtitle: 'Cualquier lugar',
              icon: Icons.public,
              selected: selectedOption == ScopeOption.world,
              onTap: () => _selectOption(context, ScopeOption.world),
            ),
            const SizedBox(height: 10),
            _ScopeOptionTile(
              option: ScopeOption.country,
              title: 'Mi país',
              subtitle: 'PE',
              icon: Icons.flag_outlined,
              selected: selectedOption == ScopeOption.country,
              onTap: () => _selectOption(context, ScopeOption.country),
            ),
            const SizedBox(height: 10),
            _ScopeOptionTile(
              option: ScopeOption.nearby,
              title: 'Cerca',
              subtitle: '~5 km',
              icon: Icons.radar,
              selected: selectedOption == ScopeOption.nearby,
              onTap: () => _selectOption(context, ScopeOption.nearby),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _selectOption(
      BuildContext context,
      ScopeOption option,
      ) async {
    try {
      await onSelected?.call(option);

      if (context.mounted) {
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo guardar el alcance. Intenta otra vez.'),
        ),
      );
    }
  }


}

class _ScopeOptionTile extends StatelessWidget {
  const _ScopeOptionTile({
    required this.option,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final ScopeOption option;
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? Colores.senal.withValues(alpha: 0.08)
          : Colores.superficieAlta,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: selected ? Colores.senal : Colores.linea,
          width: 1.5,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: selected ? Colores.senal : Colores.linea,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  size: 22,
                  color: selected ? Colores.fondo : Colores.texto,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: Tipos.texto(17, peso: FontWeight.w600),
                ),
              ),
              Text(
                subtitle,
                style: Tipos.mono(13, color: Colores.textoSecundario),
              ),
              const SizedBox(width: 12),
              if (selected)
                Container(
                  width: 24,
                  height: 24,
                  decoration: const BoxDecoration(
                    color: Colores.senal,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    LucideIcons.check,
                    size: 14,
                    color: Colores.fondo,
                  ),
                )
              else
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colores.lineaFuerte,
                      width: 1.5,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}