import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:high_five/models/scope_option.dart';
import 'package:high_five/repositories/user_preferences_repository.dart';
import 'package:high_five/services/statistics_service.dart';

enum StatisticsStatus { loading, ready, empty, error, offline }

class HomeViewModel extends ChangeNotifier {
  HomeViewModel(this._preferencesRepository, this._statisticsService);

  final UserPreferencesRepository _preferencesRepository;
  final StatisticsService _statisticsService;

  ScopeOption _scope = ScopeOption.world;
  bool _isLoading = true;
  String? _errorMessage;
  StatisticsStatus _statisticsStatus = StatisticsStatus.loading;
  GlobalStatistics? _statistics;
  StreamSubscription<bool>? _statisticsConnection;
  Timer? _statisticsTimer;
  bool _statisticsOnline = false;
  int _statisticsRequest = 0;

  ScopeOption get scope => _scope;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  StatisticsStatus get statisticsStatus => _statisticsStatus;
  GlobalStatistics? get statistics => _statistics;

  Future<void> loadPreferences() async {
    try {
      _scope = await _preferencesRepository.loadScope();
      _errorMessage = null;
    } catch (_) {
      _scope = ScopeOption.world;
      _errorMessage = 'No se pudo cargar el alcance guardado.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> selectScope(ScopeOption option) async {
    await _preferencesRepository.saveScope(option);
    _scope = option;
    _errorMessage = null;
    notifyListeners();
  }

  void watchStatistics(Stream<bool> connection) {
    _statisticsConnection = connection.distinct().listen(
      (online) {
        _statisticsOnline = online;
        _statisticsTimer?.cancel();
        if (!online) {
          _clearStatistics(StatisticsStatus.offline);
          return;
        }
        unawaited(refreshStatistics());
        _statisticsTimer = Timer.periodic(const Duration(minutes: 1), (_) {
          unawaited(refreshStatistics(showLoading: false));
        });
      },
      onError: (Object error) {
        _statisticsOnline = false;
        _statisticsTimer?.cancel();
        _clearStatistics(StatisticsStatus.offline);
      },
    );
  }

  Future<void> refreshStatistics({bool showLoading = true}) async {
    if (!_statisticsOnline) return;
    final request = ++_statisticsRequest;
    if (showLoading) {
      _statistics = null;
      _statisticsStatus = StatisticsStatus.loading;
      notifyListeners();
    }
    try {
      final fresh = await _statisticsService.load().timeout(
        const Duration(seconds: 10),
      );
      if (request != _statisticsRequest) return;
      _statistics = fresh;
      _statisticsStatus = fresh.matches == 0
          ? StatisticsStatus.empty
          : StatisticsStatus.ready;
    } catch (_) {
      if (request != _statisticsRequest) return;
      _statistics = null;
      _statisticsStatus = StatisticsStatus.error;
    }
    notifyListeners();
  }

  void _clearStatistics(StatisticsStatus status) {
    _statisticsRequest++;
    _statistics = null;
    _statisticsStatus = status;
    notifyListeners();
  }

  @override
  void dispose() {
    _statisticsRequest++;
    _statisticsTimer?.cancel();
    unawaited(_statisticsConnection?.cancel());
    super.dispose();
  }
}
