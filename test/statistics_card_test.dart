import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:high_five/app_theme.dart';
import 'package:high_five/repositories/user_preferences_repository.dart';
import 'package:high_five/services/statistics_service.dart';
import 'package:high_five/viewmodels/home_viewmodel.dart';
import 'package:high_five/views/statistics_card.dart';

class _Preferences implements UserPreferencesRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StatisticsService implements StatisticsService {
  final requests = <Completer<GlobalStatistics>>[];

  @override
  Future<GlobalStatistics> load() {
    final request = Completer<GlobalStatistics>();
    requests.add(request);
    return request.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets(
    'E12: muestra los estados y descarta datos viejos al desconectar',
    (tester) async {
      final connection = StreamController<bool>();
      final service = _StatisticsService();
      final model = HomeViewModel(_Preferences(), service);
      model.watchStatistics(connection.stream);

      await tester.pumpWidget(
        MaterialApp(
          theme: temaHighFive(),
          home: Scaffold(
            body: ListenableBuilder(
              listenable: model,
              builder: (_, _) => StatisticsCard(
                status: model.statisticsStatus,
                statistics: model.statistics,
                onRefresh: model.refreshStatistics,
                myCountry: 'PE',
              ),
            ),
          ),
        ),
      );

      expect(find.text('Cargando estadísticas…'), findsOneWidget);
      connection.add(true);
      await tester.pumpAndSettle();
      final now = DateTime(2026, 11, 25, 9, 30);
      service.requests.last.complete(
        GlobalStatistics(matches: 8, countries: 3, updatedAt: now),
      );
      await tester.pumpAndSettle();
      expect(find.text('8'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.textContaining('Actualizado'), findsOneWidget);

      await tester.pump(const Duration(minutes: 1));
      expect(service.requests, hasLength(2));
      final pending = service.requests.last;
      connection.add(false);
      await tester.pumpAndSettle();
      pending.complete(
        GlobalStatistics(matches: 9, countries: 3, updatedAt: now),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Sin conexión'), findsOneWidget);
      expect(find.text('8'), findsNothing);
      expect(find.text('9'), findsNothing);
      expect(find.textContaining('Actualizado'), findsNothing);

      connection.add(true);
      await tester.pumpAndSettle();
      service.requests.last.completeError(StateError('No disponible'));
      await tester.pumpAndSettle();
      expect(
        find.text('No se pudieron cargar las estadísticas.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Cargando estadísticas…'), findsOneWidget);
      service.requests.last.complete(
        GlobalStatistics(matches: 0, countries: 0, updatedAt: now),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sin choques en las últimas 24 h.'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      model.dispose();
      unawaited(connection.close());
      await tester.pump();
    },
  );
}
