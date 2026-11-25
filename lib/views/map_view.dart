import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app_theme.dart';
import '../models/encounter_record.dart';
import '../repositories/encounter_repository.dart';
import '../services/city_geocoder.dart';
import '../viewmodels/history_viewmodel.dart';
import '../viewmodels/map_viewmodel.dart';

/// E11: mapa mundial de tus encuentros (OpenStreetMap) y ranking por ciudad.
///
/// Todo sale de la bitácora local: el historial nunca se sube para dibujarlo.
class MapView extends StatefulWidget {
  const MapView({
    super.key,
    required this.repository,
    this.geocoder,
    this.tileProvider,
    this.onOpenHistory,
  });

  final EncounterRepository repository;
  final CityGeocoder? geocoder;

  /// Para los tests (sin red). En la app, los mosaicos se piden a OpenStreetMap.
  final TileProvider? tileProvider;

  /// E11-04: «Ver en la bitácora». Por defecto vuelve a la pantalla anterior,
  /// que es la Bitácora (desde ahí se abre el mapa).
  final VoidCallback? onOpenHistory;

  @override
  State<MapView> createState() => _MapViewState();
}

class _MapViewState extends State<MapView> {
  late final _vm = MapViewModel(
    repository: widget.repository,
    geocoder: widget.geocoder,
  );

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

  void _openHistory() {
    Navigator.of(context).pop(); // cierra el resumen
    (widget.onOpenHistory ?? () => Navigator.of(context).maybePop())();
  }

  void _showSummary(CityStat stat) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CitySummary(stat: stat, onOpenHistory: _openHistory),
    );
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
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(LucideIcons.arrowLeft),
          ),
          title: Text('Mapa', style: Tipos.texto(16, peso: FontWeight.w600)),
        ),
        body: switch (_vm.status) {
          MapStatus.loading => const Center(child: CircularProgressIndicator()),
          MapStatus.error => _Message(
            icon: LucideIcons.triangleAlert,
            title: _vm.errorMessage ?? 'Algo salió mal.',
            action: FilledButton(
              onPressed: _vm.load,
              child: const Text('Reintentar'),
            ),
          ),
          MapStatus.ready => Column(
            children: [
              Expanded(
                flex: 5,
                child: Stack(
                  children: [
                    _EncounterMap(
                      vm: _vm,
                      tileProvider: widget.tileProvider,
                      onPinTap: _showSummary,
                    ),
                    if (_vm.tilesOffline) const _OfflineBanner(),
                  ],
                ),
              ),
              Expanded(
                flex: 4,
                child: _vm.isEmpty
                    ? const _Message(
                        icon: LucideIcons.mapPin,
                        title: 'Aún no hay ciudades',
                        subtitle: 'Cuando choques con alguien, su ciudad aparecerá aquí.',
                      )
                    : _Ranking(vm: _vm, onTap: _showSummary),
              ),
            ],
          ),
        },
      ),
    );
  }
}

class _EncounterMap extends StatelessWidget {
  const _EncounterMap({
    required this.vm,
    required this.onPinTap,
    this.tileProvider,
  });

  final MapViewModel vm;
  final TileProvider? tileProvider;
  final ValueChanged<CityStat> onPinTap;

  static LatLng _latLng(GeoPoint p) => LatLng(p.lat, p.lon);

  @override
  Widget build(BuildContext context) {
    final pins = vm.pins;
    final points = {
      for (final pin in pins) pin.center!,
      for (final arc in vm.arcs) arc.from,
    }.toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final camera = MapViewModel.cameraFor(points, (
          width: constraints.maxWidth,
          height: constraints.maxHeight,
        ));
        return _buildMap(camera, pins);
      },
    );
  }

  Widget _buildMap(
    ({GeoPoint center, double zoom}) camera,
    List<CityStat> pins,
  ) {
    return FlutterMap(
      // Si aparecen ciudades nuevas (por ejemplo, recién ubicadas), se vuelve a encuadrar.
      key: ValueKey('${pins.length}-${vm.arcs.length}'),
      options: MapOptions(
        initialCenter: _latLng(camera.center),
        initialZoom: camera.zoom,
        minZoom: 1,
        maxZoom: 12,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.example.high_five',
          tileProvider: tileProvider,
          errorTileCallback: (_, _, _) => vm.markTilesOffline(),
        ),
        PolylineLayer(
          polylines: [
            for (final arc in vm.arcs)
              for (final segment in MapViewModel.arcSegments(arc.from, arc.to))
                Polyline(
                  points: [for (final p in segment) _latLng(p)],
                  strokeWidth: arc.count > 1 ? 3 : 2,
                  color: Colores.choque.withValues(alpha: 0.75),
                ),
          ],
        ),
        MarkerLayer(
          markers: [
            // Tu ciudad: el punto de partida de los arcos.
            for (final origin in {for (final a in vm.arcs) a.from})
              Marker(
                point: _latLng(origin),
                width: 16,
                height: 16,
                child: const _OriginDot(),
              ),
            for (final pin in pins)
              Marker(
                point: _latLng(pin.center!),
                width: 76,
                height: 32,
                child: _CityPin(stat: pin, onTap: () => onPinTap(pin)),
              ),
          ],
        ),
        // E11-01: atribución visible, como pide OpenStreetMap.
        SimpleAttributionWidget(
          source: Text(
            'OpenStreetMap',
            style: Tipos.texto(11, color: Colores.texto),
          ),
          // Fondo oscuro: el «flutter_map | ©» usa el color de texto del tema (claro).
          backgroundColor: Colores.fondo.withValues(alpha: 0.8),
        ),
      ],
    );
  }
}

class _OriginDot extends StatelessWidget {
  const _OriginDot();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Tu ciudad',
      child: Container(
        decoration: BoxDecoration(
          color: Colores.senal,
          shape: BoxShape.circle,
          border: Border.all(color: Colores.fondo, width: 3),
        ),
      ),
    );
  }
}

class _CityPin extends StatelessWidget {
  const _CityPin({required this.stat, required this.onTap});

  final CityStat stat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${stat.label}, ${stat.count} encuentros',
      child: GestureDetector(
        onTap: onTap,
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colores.choque,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colores.fondo, width: 2),
            ),
            child: Text(
              '${stat.countryCode ?? '··'} ×${stat.count}',
              style: Tipos.mono(
                12,
                color: Colores.fondo,
                peso: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 12,
      right: 12,
      top: 12,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colores.superficie,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colores.linea),
        ),
        child: Row(
          children: [
            const Icon(LucideIcons.wifiOff, size: 16, color: Colores.aviso),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Sin conexión: el mapa no carga, pero tu ranking sí.',
                style: Tipos.texto(13),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// E11-03: ciudades con más encuentros.
class _Ranking extends StatelessWidget {
  const _Ranking({required this.vm, required this.onTap});

  final MapViewModel vm;
  final ValueChanged<CityStat> onTap;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        Text('TUS CIUDADES', style: Tipos.rotulo(color: Colores.textoTenue)),
        const SizedBox(height: 4),
        for (final (index, stat) in vm.ranking.indexed)
          InkWell(
            onTap: () => onTap(stat),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: Colores.superficieAlta),
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 28,
                    child: Text(
                      '${index + 1}',
                      style: Tipos.mono(14, color: Colores.textoTenue),
                    ),
                  ),
                  _CountryBox(code: stat.countryCode),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      stat.label,
                      overflow: TextOverflow.ellipsis,
                      style: Tipos.texto(15, peso: FontWeight.w600),
                    ),
                  ),
                  Text(
                    '×${stat.count}',
                    style: Tipos.mono(15, color: Colores.choque),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    LucideIcons.chevronRight,
                    size: 16,
                    color: Colores.textoTenue,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _CountryBox extends StatelessWidget {
  const _CountryBox({this.code});

  final String? code;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colores.superficieAlta,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colores.linea),
      ),
      child: Text(code ?? '··', style: Tipos.mono(12, peso: FontWeight.w600)),
    );
  }
}

/// E11-04: resumen permitido de una ciudad (nada de la otra persona más allá de
/// lo que ya guarda la bitácora).
class _CitySummary extends StatelessWidget {
  const _CitySummary({required this.stat, required this.onOpenHistory});

  final CityStat stat;
  final VoidCallback onOpenHistory;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _CountryBox(code: stat.countryCode),
                  const SizedBox(width: 12),
                  Expanded(child: Text(stat.label, style: Tipos.titulo(26))),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                stat.count == 1 ? '1 encuentro' : '${stat.count} encuentros',
                style: Tipos.texto(14, color: Colores.textoSecundario),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final e in stat.encounters)
                      _SummaryRow(encounter: e, now: now),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onOpenHistory,
                  icon: const Icon(LucideIcons.rotateCcwClock, size: 18),
                  label: const Text('Ver en la bitácora'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.encounter, required this.now});

  final EncounterRecord encounter;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final day = HistoryViewModel.dayTitle(encounter.happenedAt, now);
    final time = HistoryViewModel.formatTime(encounter.happenedAt);
    final distance = encounter.distanceKm;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$day · $time',
              style: Tipos.texto(14, color: Colores.textoSecundario),
            ),
          ),
          Text(
            [
              '${encounter.deltaMs} ms',
              if (distance != null) HistoryViewModel.formatDistance(distance),
            ].join(' · '),
            style: Tipos.mono(12),
          ),
        ],
      ),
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
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 32, color: Colores.textoTenue),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Tipos.texto(16, peso: FontWeight.w600),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: Tipos.texto(13, color: Colores.textoSecundario),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}
