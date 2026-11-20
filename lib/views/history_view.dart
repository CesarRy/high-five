import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:high_five/app_theme.dart';

class HistoryView extends StatelessWidget {
  const HistoryView({
    super.key,
    this.onBack,
    this.onMapPressed,
  });

  final VoidCallback? onBack;
  final VoidCallback? onMapPressed;

  static const _todayEncounters = [
    _EncounterEntry(
      countryCode: 'JP',
      location: 'Tokio, Japón',
      time: '14:32',
      timeDifference: '197 ms',
      distance: '15.432 km',
      sharedInterests: ['Música', 'Cine'],
      socialHandle: '@ana_music',
      socialNetwork: 'Instagram',
      sawPhoto: true,
    ),
    _EncounterEntry(
      countryCode: 'PE',
      location: 'Arequipa, Perú',
      time: '11:08',
      timeDifference: '82 ms',
      distance: '765 km',
      sharedInterests: ['Viajes'],
      sawPhoto: true,
    ),
  ];

  static const _yesterdayEncounters = [
    _EncounterEntry(
      countryCode: 'BR',
      location: 'São Paulo, Brasil',
      time: '20:15',
      timeDifference: '304 ms',
      distance: '3.482 km',
      sharedInterests: ['Videojuegos'],
      sawPhoto: false,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colores.fondo,
        surfaceTintColor: Colors.transparent,
        foregroundColor: Colores.texto,
        centerTitle: true,
        leading: IconButton(
          tooltip: 'Volver',
          onPressed: onBack ?? () => Navigator.of(context).maybePop(),
          icon: const Icon(LucideIcons.arrowLeft),
        ),
        title: Text(
          'Bitácora',
          style: Tipos.texto(16, peso: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'Mapa',
            onPressed: onMapPressed,
            icon: const Icon(LucideIcons.map),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          const Row(
            children: [
              Expanded(
                child: _HistoryStat(value: '24', label: 'choques'),
              ),
              SizedBox(width: 8),
              Expanded(
                child: _HistoryStat(value: '9', label: 'países'),
              ),
              SizedBox(width: 8),
              Expanded(
                child: _HistoryStat(
                  value: '82 ms',
                  label: 'tu récord',
                  highlighted: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _DaySection(
            title: 'HOY',
            encounters: _todayEncounters,
          ),
          const SizedBox(height: 16),
          _DaySection(
            title: 'AYER',
            encounters: _yesterdayEncounters,
          ),
        ],
      ),
    );
  }
}

class _HistoryStat extends StatelessWidget {
  const _HistoryStat({
    required this.value,
    required this.label,
    this.highlighted = false,
  });

  final String value;
  final String label;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final valueColor = highlighted ? Colores.senal : Colores.texto;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: highlighted
            ? Colores.senal.withValues(alpha: 0.10)
            : Colores.superficieBaja,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: highlighted
              ? Colores.senal.withValues(alpha: 0.35)
              : Colores.linea,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: Tipos.titulo(25, color: valueColor),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: Tipos.texto(11, color: Colores.textoTenue),
          ),
        ],
      ),
    );
  }
}

class _DaySection extends StatelessWidget {
  const _DaySection({
    required this.title,
    required this.encounters,
  });

  final String title;
  final List<_EncounterEntry> encounters;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Tipos.rotulo(color: Colores.textoTenue),
        ),
        const SizedBox(height: 4),
        for (final encounter in encounters)
          _EncounterRow(encounter: encounter),
      ],
    );
  }
}

class _EncounterRow extends StatelessWidget {
  const _EncounterRow({
    required this.encounter,
  });

  final _EncounterEntry encounter;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colores.superficieAlta),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colores.superficieAlta,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colores.linea),
            ),
            child: Text(
              encounter.countryCode,
              style: Tipos.mono(13, peso: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        encounter.location,
                        overflow: TextOverflow.ellipsis,
                        style: Tipos.texto(15, peso: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      encounter.time,
                      style: Tipos.texto(
                        12,
                        color: Colores.textoTenue,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${encounter.timeDifference} · ${encounter.distance}',
                      style: Tipos.mono(
                        11,
                        color: Colores.textoSecundario,
                      ),
                    ),
                    for (final interest in encounter.sharedInterests)
                      _InterestTag(label: interest),
                  ],
                ),
                if (encounter.socialHandle != null) ...[
                  const SizedBox(height: 8),
                  _SocialTag(
                    handle: encounter.socialHandle!,
                    network: encounter.socialNetwork!,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            encounter.sawPhoto ? LucideIcons.camera : LucideIcons.cameraOff,
            size: 17,
            color: encounter.sawPhoto
                ? Colores.textoSecundario
                : Colores.textoTenue,
          ),
        ],
      ),
    );
  }
}

class _InterestTag extends StatelessWidget {
  const _InterestTag({
    required this.label,
  });

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: Colores.choque.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: Tipos.texto(10, color: Colores.choque),
      ),
    );
  }
}

class _SocialTag extends StatelessWidget {
  const _SocialTag({
    required this.handle,
    required this.network,
  });

  final String handle;
  final String network;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(7, 4, 9, 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Colores.choque.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            LucideIcons.userCheck,
            size: 13,
            color: Colores.choque,
          ),
          const SizedBox(width: 6),
          Text(
            '$handle · $network',
            style: Tipos.mono(11, color: Colores.choque),
          ),
        ],
      ),
    );
  }
}

class _EncounterEntry {
  const _EncounterEntry({
    required this.countryCode,
    required this.location,
    required this.time,
    required this.timeDifference,
    required this.distance,
    required this.sharedInterests,
    required this.sawPhoto,
    this.socialHandle,
    this.socialNetwork,
  });

  final String countryCode;
  final String location;
  final String time;
  final String timeDifference;
  final String distance;
  final List<String> sharedInterests;
  final bool sawPhoto;
  final String? socialHandle;
  final String? socialNetwork;
}