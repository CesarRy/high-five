import 'dart:async';

import 'package:flutter/material.dart';
import 'package:high_five/repositories/user_preferences_repository.dart';
import 'package:high_five/services/preferences_service.dart';
import 'package:high_five/viewmodels/home_viewmodel.dart';
import 'package:high_five/views/history_view.dart';
import 'package:high_five/views/instant_view.dart';
import 'package:high_five/views/profile_view.dart';
import 'package:high_five/views/room_sheet.dart';
import 'package:high_five/views/scope_sheet.dart';
import 'package:high_five/models/interest.dart';
import 'package:high_five/services/affinity.dart';
import 'package:high_five/services/room_service.dart';
import 'package:high_five/viewmodels/room_viewmodel.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:high_five/models/scope_option.dart';
import 'package:high_five/app_theme.dart';
import 'package:high_five/services/presence_service.dart';
import 'package:high_five/viewmodels/presence_viewmodel.dart';
import 'package:high_five/services/matchmaking_service.dart';
import 'package:flutter/services.dart';

class HomeView extends StatefulWidget {
  const HomeView({
    super.key,
  });

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  late final HomeViewModel _viewModel;
  late final PresenceViewModel _presenceViewModel;
  late final RoomViewModel _roomViewModel;

  String get _scopeLabel => switch (_viewModel.scope) {
    ScopeOption.world => 'Mundo',
    ScopeOption.country => 'Mi país',
    ScopeOption.nearby => 'Cerca',
  };

  String? _lastHandledMatchId;

  void _handleMatch() {
    final match = _presenceViewModel.matchResult;

    if (match == null || match.matchId == _lastHandledMatchId) return;

    _lastHandledMatchId = match.matchId;
    unawaited(HapticFeedback.heavyImpact());

    // E4: un segundo para ver «¡High five!» y se abre el instante (cámara, foto, 5 s).
    Future<void>.delayed(const Duration(milliseconds: 1100), () async {
      if (!mounted || _presenceViewModel.matchResult?.matchId != match.matchId) return;
      final notice = await Navigator.of(context).push(
        MaterialPageRoute<String>(builder: (_) => InstantView(match: match)),
      );
      if (!mounted) return;
      // Al volver del instante, el encuentro se cierra y el botón queda listo.
      await _presenceViewModel.finishEncounter();
      if (mounted && notice != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(notice)));
      }
    });
  }

  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    final preferences = UserPreferencesRepository(PreferencesService());
    _viewModel = HomeViewModel(preferences);
    _presenceViewModel = PresenceViewModel(
      service: PresenceService(),
      matchmakingService: MatchmakingService(),
      initialScope: _viewModel.scope,
      preferences: preferences,
    );
    _presenceViewModel.addListener(_handleMatch);
    _roomViewModel = RoomViewModel(
      service: RoomService(),
      preferences: preferences,
      beforeLeave: () => _presenceViewModel.changeRoom(null),
    );
    _roomViewModel.addListener(_syncRoom);

    unawaited(_viewModel.loadPreferences());
    unawaited(_roomViewModel.restore());
  }

  @override
  void dispose() {
    // TODO: implement dispose
    _viewModel.dispose();
    _roomViewModel.removeListener(_syncRoom);
    _roomViewModel.dispose();
    _presenceViewModel.removeListener(_handleMatch);
    _presenceViewModel.dispose();
    super.dispose();
  }

  Future<void> _selectScope(ScopeOption option) async {
    await _viewModel.selectScope(option);
    await _presenceViewModel.changeScope(option);
  }

  /// E7: la sala elegida pasa a la búsqueda (y al contador).
  void _syncRoom() {
    unawaited(_presenceViewModel.changeRoom(_roomViewModel.code));

    final notice = _roomViewModel.notice;
    if (notice != null && mounted) {
      _roomViewModel.clearNotice();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(notice)));
    }
  }

  void _openRoomSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => RoomSheet(vm: _roomViewModel),
    );
  }

  Future<void> _startSearch() async {
    if (_presenceViewModel.isSearching || _presenceViewModel.isStarting) {
      return;
    }

    await _presenceViewModel.startSearching();
  }

  void _openScopeSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => ScopeSheet(
        selectedOption: _viewModel.scope,
        onSelected: _selectScope,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(listenable: Listenable.merge([_viewModel, _presenceViewModel]), builder: (context, _) {
      final match = _presenceViewModel.matchResult;
      final isEncounter = match != null;
      final buttonColor = isEncounter ? Colores.choque : Colores.senal;
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              AnimatedOpacity(
                opacity: isEncounter ? 0.35 : 1,
                duration: const Duration(milliseconds: 200),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Sala',
                        onPressed: isEncounter ? null : _openRoomSheet,
                        icon: Icon(
                          LucideIcons.users,
                          color: _presenceViewModel.room != null
                              ? Colores.senal
                              : null,
                        ),
                      ),
                      Expanded(
                        child: Center(
                          child: _PresenceBadge(
                            count: _presenceViewModel.availableCount,
                            isConnected: _presenceViewModel.isConnected,
                            isSearching: _presenceViewModel.isSearching,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Perfil invisible',
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const ProfileView(),
                            ),
                          );
                        },
                        icon: const Icon(LucideIcons.eyeOff),
                      ),
                      IconButton(
                        tooltip: 'Tus encuentros',
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const HistoryView(),
                            ),
                          );
                        },
                        icon: const Icon(LucideIcons.rotateCcwClock),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              if (!isEncounter && _presenceViewModel.room != null)
                OutlinedButton(
                  onPressed: _openRoomSheet,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: const StadiumBorder(),
                    side: const BorderSide(color: Colores.senal),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(LucideIcons.users, size: 16),
                      const SizedBox(width: 8),
                      const Text('Sala '),
                      Text(_presenceViewModel.room!, style: Tipos.mono(14)),
                      const SizedBox(width: 8),
                      const Icon(LucideIcons.chevronDown, size: 14),
                    ],
                  ),
                )
              else if (!isEncounter)
                OutlinedButton(
                  onPressed: _openScopeSheet,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: const StadiumBorder(),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(LucideIcons.globe, size: 16),
                      const SizedBox(width: 8),
                      Text(_scopeLabel),
                      const SizedBox(width: 8),
                      const Icon(LucideIcons.chevronDown, size: 14),
                    ],
                  ),
                )
              else
                const SizedBox(height: 38),

              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        button: true,
                        label: 'Chocar',
                        child: InkWell(
                          onTap: isEncounter ||
                              _presenceViewModel.isSearching ||
                              _presenceViewModel.isStarting
                              ? null
                              : _startSearch,
                          customBorder: const CircleBorder(),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutBack,
                            width: isEncounter ? 264 : 228,
                            height: isEncounter ? 264 : 228,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: buttonColor,
                              boxShadow: [
                                BoxShadow(
                                  color: buttonColor.withValues(
                                    alpha: isEncounter ? 0.35 : 0.25,
                                  ),
                                  blurRadius: isEncounter ? 90 : 54,
                                  offset: const Offset(0, 20),
                                ),
                              ],
                            ),
                            child: Icon(
                              LucideIcons.hand,
                              size: isEncounter ? 112 : 100,
                              color: Colores.fondo,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),
                      if (isEncounter) ...[
                        Text(
                          '¡High five!',
                          style: Tipos.titulo(56, color: Colores.choque),
                        ),
                        const SizedBox(height: 18),
                        _CountryBadge(
                          pais: match.partnerCountry,
                          ciudad: match.partnerCity,
                        ),
                        const SizedBox(height: 14),
                        Text.rich(
                          TextSpan(
                            children: [
                              const TextSpan(text: 'a '),
                              TextSpan(
                                text: '${match.deltaMs} ms',
                                style: Tipos.mono(15),
                              ),
                              const TextSpan(text: ' de diferencia'),
                              // E6-05: distancia solo si se pudo calcular.
                              if (match.distanceKm case final km?) ...[
                                const TextSpan(text: ' · '),
                                TextSpan(
                                  text: Affinity.formatDistance(
                                    km,
                                    fine: match.distanceFine,
                                  ),
                                  style: Tipos.mono(15),
                                ),
                              ],
                            ],
                          ),
                          style: Tipos.texto(15, color: Colores.textoSecundario),
                        ),
                        // E6-02: solo lo que tienen en común.
                        if (match.sharedInterests.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          _SharedInterests(names: match.sharedInterests),
                        ],
                        const SizedBox(height: 24),
                        TextButton(
                          onPressed: _presenceViewModel.finishEncounter,
                          child: const Text('Volver al botón'),
                        ),
                      ] else ...[
                        Text(
                          _presenceViewModel.isStarting
                              ? 'Conectando…'
                              : _presenceViewModel.isSearching
                              ? 'Buscando…'
                              : 'Presiona',
                          style: Tipos.titulo(34),
                        ),
                        if (_presenceViewModel.isSearching)
                          TextButton(
                            onPressed: _presenceViewModel.stopSearching,
                            child: const Text('Cancelar búsqueda'),
                          ),
                        if (!_presenceViewModel.isSearching &&
                            !_presenceViewModel.isStarting) ...[
                          const SizedBox(height: 8),
                          Text(
                            'para encontrar a alguien',
                            style: Tipos.texto(16, color: Colores.textoSecundario),
                          ),
                        ],
                      ],
                      if (_presenceViewModel.errorMessage != null)
                        Text(
                          _presenceViewModel.errorMessage!,
                          textAlign: TextAlign.center,
                          style: Tipos.texto(13, color: Colores.aviso),
                        ),
                    ],
                  ),
                ),
              ),
              AnimatedOpacity(
                opacity: isEncounter ? 0 : 1,
                duration: const Duration(milliseconds: 200),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  child: _StatisticsCard(miPais: _presenceViewModel.ubicacion?.pais),
                ),

              ),
            ],
          ),
        ),
      );
    });
  }
}

class _PresenceBadge extends StatelessWidget {
  const _PresenceBadge({
    required this.count,
    required this.isConnected,
    required this.isSearching,
  });

  final int count;
  final bool isConnected;
  final bool isSearching;

  @override
  Widget build(BuildContext context) {
    final label = !isConnected
        ? 'Sin conexión'
        : isSearching
        ? '$count personas aquí'
        : '$count personas aquí';

    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colores.superficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colores.linea),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: isConnected ? Colores.senal : Colores.textoTenue,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(label, style: Tipos.texto(13)),
        ],
      ),
    );
  }
}
class _StatisticsCard extends StatelessWidget {
  const _StatisticsCard({this.miPais});

  /// E5: tu país real (`··` mientras el GPS responde).
  final String? miPais;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: Colores.superficieBaja,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colores.linea),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const _Statistic(value: '1 284', label: 'choques en 24 h'),
          const _Statistic(value: '42', label: 'países'),
          _Statistic(value: miPais ?? '··', label: 'tu país'),
        ],
      ),
    );
  }
}

class _Statistic extends StatelessWidget {
  const _Statistic({
    required this.value,
    required this.label,
  });

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: Tipos.mono(18)),
        const SizedBox(height: 3),
        Text(
          label,
          style: Tipos.texto(11, color: Colores.textoTenue),
        ),
      ],
    );
  }
}

/// E5: «[JP] Tokio»: de dónde es la persona con la que chocaste.
class _CountryBadge extends StatelessWidget {
  const _CountryBadge({this.pais, this.ciudad});

  final String? pais;
  final String? ciudad;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: Colores.superficieAlta,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colores.linea),
          ),
          child: Text(pais ?? '··', style: Tipos.mono(14)),
        ),
        const SizedBox(width: 10),
        Text(ciudad ?? 'Ciudad desconocida', style: Tipos.texto(16)),
      ],
    );
  }
}

/// E6-02: los intereses que comparten. Nunca se muestran los del otro que no tienes.
class _SharedInterests extends StatelessWidget {
  const _SharedInterests({required this.names});

  final List<String> names;

  @override
  Widget build(BuildContext context) {
    final interests = Interest.fromNames(names);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final interest in interests)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colores.superficieAlta,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colores.linea),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(interest.icon, size: 14, color: Colores.choque),
                const SizedBox(width: 6),
                Text(interest.label, style: Tipos.texto(13)),
              ],
            ),
          ),
      ],
    );
  }
}
