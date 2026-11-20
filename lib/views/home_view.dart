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

class HomeView extends StatefulWidget {
  const HomeView({
    super.key,
    this.onHighFivePressed,
    this.onRoomPressed,
    this.onProfilePressed,
    this.onMapPressed,
    this.onScopePressed,
  });

  final VoidCallback? onHighFivePressed;
  final VoidCallback? onRoomPressed;
  final VoidCallback? onProfilePressed;
  final VoidCallback? onMapPressed;
  final VoidCallback? onScopePressed;

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  late final HomeViewModel _viewModel;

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

    unawaited(_viewModel.loadPreferences());
  }

  @override
  void dispose() {
    // TODO: implement dispose
    _viewModel.dispose();
    super.dispose();
  }

  void _openScopeSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => ScopeSheet(
        selectedOption: _viewModel.scope,
        onSelected: _viewModel.selectScope,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(listenable: _viewModel, builder: (context, _) {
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
                      onPressed: widget.onRoomPressed,
                      icon: const Icon(LucideIcons.users),
                    ),
                    const Expanded(
                      child: Center(
                        child: _PresenceBadge(),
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
                          onTap: widget.onHighFivePressed,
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
                        'Presiona',
                        style: Tipos.titulo(34),
                      ),
                      const SizedBox(height: 8),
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
  const _PresenceBadge();

  @override
  Widget build(BuildContext context) {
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
            decoration: const BoxDecoration(
              color: Colores.senal,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '128 personas aquí',
            style: Tipos.texto(13),
          ),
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