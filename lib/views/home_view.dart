import 'dart:async';

import 'package:flutter/material.dart';
import 'package:high_five/repositories/user_preferences_repository.dart';
import 'package:high_five/services/preferences_service.dart';
import 'package:high_five/viewmodels/home_viewmodel.dart';
import 'package:high_five/views/history_view.dart';
import 'package:high_five/views/profile_view.dart';
import 'package:high_five/views/scope_sheet.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:high_five/models/scope_option.dart';
import 'package:high_five/app_theme.dart';
import 'package:high_five/services/presence_service.dart';
import 'package:high_five/viewmodels/presence_viewmodel.dart';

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

  String get _scopeLabel => switch (_viewModel.scope) {
    ScopeOption.world => 'Mundo',
    ScopeOption.country => 'Mi país',
    ScopeOption.nearby => 'Cerca',
  };

  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    _viewModel = HomeViewModel(
      UserPreferencesRepository(
        PreferencesService(),
      )
    );
    _presenceViewModel = PresenceViewModel(
      service: PresenceService(),
      initialScope: _viewModel.scope,
    );

    unawaited(_viewModel.loadPreferences());
  }

  @override
  void dispose() {
    // TODO: implement dispose
    _viewModel.dispose();
    _presenceViewModel.dispose();
    super.dispose();
  }

  Future<void> _selectScope(ScopeOption option) async {
    await _viewModel.selectScope(option);
    await _presenceViewModel.changeScope(option);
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
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Sala',
                      onPressed: () {},
                      icon: const Icon(LucideIcons.users),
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
              const SizedBox(height: 18),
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
              ),
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        button: true,
                        label: 'Chocar',
                        child: InkWell(
                          onTap: _presenceViewModel.isSearching ||
                              _presenceViewModel.isStarting
                              ? null
                              : _startSearch,
                          customBorder: const CircleBorder(),
                          child: Container(
                            width: 228,
                            height: 228,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colores.senal,
                              boxShadow: [
                                BoxShadow(
                                  color: Colores.senal.withValues(alpha: 0.25),
                                  blurRadius: 54,
                                  offset: const Offset(0, 20),
                                ),
                              ],
                            ),
                            child: const Icon(
                              LucideIcons.hand,
                              size: 100,
                              color: Colores.fondo,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),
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
                      const SizedBox(height: 8),
                      if (!_presenceViewModel.isSearching &&
                          !_presenceViewModel.isStarting)
                        Text(
                          'para encontrar a alguien',
                          style: Tipos.texto(
                            16,
                            color: Colores.textoSecundario,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: _StatisticsCard(),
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
  const _StatisticsCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: Colores.superficieBaja,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colores.linea),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _Statistic(value: '1 284', label: 'choques en 24 h'),
          _Statistic(value: '42', label: 'países'),
          _Statistic(value: 'PE', label: 'tu país'),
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