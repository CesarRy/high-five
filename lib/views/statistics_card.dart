import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app_theme.dart';
import '../services/statistics_service.dart';
import '../viewmodels/home_viewmodel.dart';

class StatisticsCard extends StatelessWidget {
  const StatisticsCard({
    super.key,
    required this.status,
    required this.statistics,
    required this.onRefresh,
    this.myCountry,
  });

  final StatisticsStatus status;
  final GlobalStatistics? statistics;
  final VoidCallback onRefresh;
  final String? myCountry;

  @override
  Widget build(BuildContext context) {
    final data = statistics;
    final time = data == null
        ? null
        : MaterialLocalizations.of(context)
              .formatTimeOfDay(TimeOfDay.fromDateTime(data.updatedAt));
    final message = switch (status) {
      StatisticsStatus.loading => 'Cargando estadísticas…',
      StatisticsStatus.ready => 'Actualizado $time · por hora',
      StatisticsStatus.empty => 'Sin choques en las últimas 24 h.',
      StatisticsStatus.error => 'No se pudieron cargar las estadísticas.',
      StatisticsStatus.offline => 'Sin conexión. Estadísticas no disponibles.',
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: Colores.superficieBaja,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colores.linea),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _Statistic(
                value: data?.matches.toString() ?? '··',
                label: 'choques en 24 h',
              ),
              _Statistic(
                value: data?.countries.toString() ?? '··',
                label: 'países',
              ),
              _Statistic(value: myCountry ?? '··', label: 'tu país'),
            ],
          ),
          const SizedBox(height: 8),
          Text(message, style: Tipos.texto(11, color: Colores.textoSecundario)),
          if (status == StatisticsStatus.empty && time != null)
            Text(
              'Actualizado $time',
              style: Tipos.texto(11, color: Colores.textoTenue),
            ),
          if (status == StatisticsStatus.error)
            TextButton.icon(
              onPressed: onRefresh,
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              icon: const Icon(LucideIcons.refreshCw, size: 14),
              label: const Text('Reintentar'),
            ),
        ],
      ),
    );
  }
}

class _Statistic extends StatelessWidget {
  const _Statistic({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: Tipos.mono(18)),
          const SizedBox(height: 3),
          Text(label, style: Tipos.texto(11, color: Colores.textoTenue)),
        ],
      ),
    );
  }
}
