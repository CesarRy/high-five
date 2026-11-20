import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:high_five/app_theme.dart';
class ProfileView extends StatelessWidget {
  const ProfileView({
    super.key,
    this.onBack,
  });

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colores.fondo,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          tooltip: 'Volver',
          onPressed: onBack ?? () => Navigator.of(context).maybePop(),
          icon: const Icon(LucideIcons.arrowLeft, color: Colores.texto),
        ),
      ),
      body: ListView(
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
          const SizedBox(height: 22),
          const _InterestsGrid(),
          const SizedBox(height: 16),
          const _SelectionCount(),
          const SizedBox(height: 24),
          const _SocialAccountCard(),
          const SizedBox(height: 12),
          const _LocationPrivacyCard(),
        ],
      ),
    );
  }
}

class _InterestsGrid extends StatelessWidget {
  const _InterestsGrid();

  static const _interests = [
    _InterestOptionData('Música', Icons.music_note, true),
    _InterestOptionData('Cine', Icons.movie_outlined, true),
    _InterestOptionData('Viajes', Icons.flight, true),
    _InterestOptionData('Videojuegos', Icons.sports_esports, false),
    _InterestOptionData('Lectura', Icons.menu_book, false),
    _InterestOptionData('Deportes', Icons.sports_basketball, false),
    _InterestOptionData('Arte', Icons.palette_outlined, false),
    _InterestOptionData('Comida', Icons.restaurant, false),
  ];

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
        for (final interest in _interests)
          _InterestOption(
            label: interest.label,
            icon: interest.icon,
            selected: interest.selected,
          ),
      ],
    );
  }
}

class _InterestOptionData {
  const _InterestOptionData(this.label, this.icon, this.selected);

  final String label;
  final IconData icon;
  final bool selected;
}

class _InterestOption extends StatelessWidget {
  const _InterestOption({
    required this.label,
    required this.icon,
    required this.selected,
  });

  final String label;
  final IconData icon;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? Colores.fondo : Colores.texto;

    return Container(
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
    );
  }
}

class _SelectionCount extends StatelessWidget {
  const _SelectionCount();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var index = 0; index < 5; index++) ...[
          if (index > 0) const SizedBox(width: 4),
          Expanded(
            child: Container(
              height: 4,
              decoration: BoxDecoration(
                color: index < 3 ? Colores.senal : Colores.linea,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ],
        const SizedBox(width: 12),
        Text(
          '3 de 5',
          style: Tipos.mono(13, color: Colores.textoSecundario),
        ),
      ],
    );
  }
}

class _SocialAccountCard extends StatelessWidget {
  const _SocialAccountCard();

  @override
  Widget build(BuildContext context) {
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
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colores.superficieAlta,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colores.lineaFuerte),
                ),
                child: Row(
                  children: [
                    Text('Instagram', style: Tipos.texto(13)),
                    const SizedBox(width: 6),
                    const Icon(
                      LucideIcons.chevronDown,
                      size: 14,
                      color: Colores.textoSecundario,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 46,
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colores.fondo,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colores.lineaFuerte),
                  ),
                  child: Text(
                    '@tu_usuario',
                    style: Tipos.mono(14, color: Colores.textoTenue),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LocationPrivacyCard extends StatelessWidget {
  const _LocationPrivacyCard();

  @override
  Widget build(BuildContext context) {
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
          Text(
            'En su mapa',
            style: Tipos.texto(14, peso: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colores.fondo,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colores.lineaFuerte),
            ),
            child: const Row(
              children: [
                _LocationOption(
                  icon: LucideIcons.building2,
                  label: 'Tu ciudad',
                  selected: true,
                ),
                _LocationOption(
                  icon: LucideIcons.locateFixed,
                  label: '500 m',
                  selected: false,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'El centro de tu ciudad, nunca dónde estás.',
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
  });

  final IconData icon;
  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? Colores.fondo : Colores.textoSecundario;

    return Expanded(
      child: Container(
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
    );
  }
}