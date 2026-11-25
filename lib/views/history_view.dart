import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:high_five/app_theme.dart';
import 'package:high_five/models/encounter_record.dart';
import 'package:high_five/repositories/encounter_repository.dart';
import 'package:high_five/viewmodels/history_viewmodel.dart';
import 'package:high_five/views/map_view.dart';

/// E10: la bitácora local. Lee del teléfono, así que funciona sin conexión.
class HistoryView extends StatefulWidget {
  const HistoryView({
    super.key,
    required this.repository,
    this.onBack,
    this.onMapPressed,
  });

  final EncounterRepository repository;
  final VoidCallback? onBack;
  final VoidCallback? onMapPressed;

  @override
  State<HistoryView> createState() => _HistoryViewState();
}

class _HistoryViewState extends State<HistoryView> {
  late final _vm = HistoryViewModel(repository: widget.repository);

  @override
  void initState() {
    super.initState();
    unawaited(_vm.load());
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  /// E11: el mapa se abre desde la bitácora y «Ver en la bitácora» vuelve aquí.
  void _openMap() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MapView(repository: widget.repository),
      ),
    );
  }

  Future<void> _confirmClear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Borrar tu bitácora?'),
        content: const Text(
          'Se eliminarán todos tus choques y tu récord de este teléfono. '
          'No se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (confirmed == true) await _vm.clear();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          backgroundColor: Colores.fondo,
          surfaceTintColor: Colors.transparent,
          foregroundColor: Colores.texto,
          centerTitle: true,
          leading: IconButton(
            tooltip: 'Volver',
            onPressed: widget.onBack ?? () => Navigator.of(context).maybePop(),
            icon: const Icon(LucideIcons.arrowLeft),
          ),
          title: Text(
            'Bitácora',
            style: Tipos.texto(16, peso: FontWeight.w600),
          ),
          actions: [
            IconButton(
              tooltip: 'Mapa',
              onPressed: widget.onMapPressed ?? _openMap,
              icon: const Icon(LucideIcons.map),
            ),
            if (_vm.stats.total > 0)
              IconButton(
                tooltip: 'Borrar bitácora',
                onPressed: _confirmClear,
                icon: const Icon(LucideIcons.trash2),
              ),
          ],
        ),
        body: switch (_vm.status) {
          HistoryStatus.loading => const Center(
            child: CircularProgressIndicator(),
          ),
          HistoryStatus.error => _Message(
            icon: LucideIcons.triangleAlert,
            title: _vm.errorMessage ?? 'Algo salió mal.',
            action: FilledButton(
              onPressed: _vm.load,
              child: const Text('Reintentar'),
            ),
          ),
          HistoryStatus.ready when _vm.isEmpty => const _Message(
            icon: LucideIcons.hand,
            title: 'Aún no hay choques',
            subtitle: 'Cada high five que des quedará anotado aquí, '
                'solo en tu teléfono.',
          ),
          HistoryStatus.ready => _HistoryList(vm: _vm),
        },
      ),
    );
  }
}

class _HistoryList extends StatelessWidget {
  const _HistoryList({required this.vm});

  final HistoryViewModel vm;

  @override
  Widget build(BuildContext context) {
    final best = vm.stats.bestDeltaMs;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        Row(
          children: [
            Expanded(
              child: _HistoryStat(
                value: '${vm.stats.total}',
                label: vm.stats.total == 1 ? 'choque' : 'choques',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _HistoryStat(
                value: '${vm.stats.countries}',
                label: vm.stats.countries == 1 ? 'país' : 'países',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _HistoryStat(
                value: best == null ? '—' : '$best ms',
                label: 'tu récord',
                highlighted: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        for (final day in vm.days) ...[
          _DaySection(
            title: day.title,
            encounters: day.encounters,
            bestDeltaMs: best,
          ),
          const SizedBox(height: 16),
        ],
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: Colores.textoTenue),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Tipos.texto(17, peso: FontWeight.w600),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 8),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: Tipos.texto(14, color: Colores.textoSecundario),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: 20),
              action!,
            ],
          ],
        ),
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
    this.bestDeltaMs,
  });

  final String title;
  final List<EncounterRecord> encounters;
  final int? bestDeltaMs;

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
          _EncounterRow(
            encounter: encounter,
            isRecord: encounter.deltaMs == bestDeltaMs,
          ),
      ],
    );
  }
}

class _EncounterRow extends StatelessWidget {
  const _EncounterRow({
    required this.encounter,
    this.isRecord = false,
  });

  final EncounterRecord encounter;
  final bool isRecord;

  @override
  Widget build(BuildContext context) {
    final distance = encounter.distanceKm;
    final details = [
      '${encounter.deltaMs} ms',
      if (distance != null) HistoryViewModel.formatDistance(distance),
    ].join(' · ');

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
              encounter.countryCode ?? '··',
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
                        encounter.city ?? 'Ciudad desconocida',
                        overflow: TextOverflow.ellipsis,
                        style: Tipos.texto(15, peso: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      HistoryViewModel.formatTime(encounter.happenedAt),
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
                      details,
                      style: Tipos.mono(
                        11,
                        color: isRecord
                            ? Colores.senal
                            : Colores.textoSecundario,
                      ),
                    ),
                    if (isRecord)
                      const _Tag(label: 'récord', color: Colores.senal),
                    for (final interest in encounter.sharedInterests)
                      _Tag(label: interest, color: Colores.choque),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: encounter.sawPhoto
                ? 'Viste su foto (ya no existe)'
                : 'No llegó a verse una foto',
            child: Icon(
              encounter.sawPhoto ? LucideIcons.camera : LucideIcons.cameraOff,
              size: 17,
              color: encounter.sawPhoto
                  ? Colores.textoSecundario
                  : Colores.textoTenue,
            ),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: Tipos.texto(10, color: color),
      ),
    );
  }
}
