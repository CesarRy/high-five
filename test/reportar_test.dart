import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:high_five/app_theme.dart';
import 'package:high_five/repositories/user_preferences_repository.dart';
import 'package:high_five/services/camera_service.dart';
import 'package:high_five/services/connection_service.dart';
import 'package:high_five/services/matchmaking_service.dart';
import 'package:high_five/services/photo_service.dart';
import 'package:high_five/services/report_service.dart';
import 'package:high_five/viewmodels/instant_viewmodel.dart';
import 'package:high_five/views/instant_view.dart';

class _NoCamera extends CameraService {
  @override
  Future<bool> encender() async => false;
}

class _Photos implements PhotoService {
  final incoming = StreamController<Uint8List>();

  @override
  Stream<Uint8List> escuchar(String matchId, String partnerUid) =>
      incoming.stream;

  @override
  Future<void> borrarMia(String matchId) async {}

  @override
  Future<void> enviar(String matchId, Uint8List jpg) async {}
}

class _Connections implements ConnectionService {
  @override
  Future<void> join(String matchId, String scopeKey) async {}

  @override
  Future<void> leave(String matchId) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Preferences implements UserPreferencesRepository {
  @override
  Future<String?> loadInstagram() async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Reports implements ReportService {
  final response = Completer<void>();
  int calls = 0;

  @override
  Future<void> report(String matchId, String partnerUid) {
    calls++;
    return response.future;
  }
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('E9: al confirmar se oculta la foto y luego vuelve al inicio', (
    tester,
  ) async {
    const match = MatchResult(
      matchId: 'r1_r2',
      partnerUid: 'otra',
      deltaMs: 120,
      scopeKey: 'world',
    );
    final photos = _Photos();
    final reports = _Reports();
    final vm = InstantViewModel(
      match: match,
      photos: photos,
      camera: _NoCamera(),
      connections: _Connections(),
      preferences: _Preferences(),
      reports: reports,
    );
    addTearDown(photos.incoming.close);
    String? notice;
    await tester.pumpWidget(
      MaterialApp(
        theme: temaHighFive(),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => notice = await Navigator.of(context).push(
                MaterialPageRoute<String>(
                  builder: (_) => InstantView(match: match, viewModel: vm),
                ),
              ),
              child: const Text('Inicio'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Inicio'));
    await tester.pumpAndSettle();
    photos.incoming.add(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR4nGNgYAAAAAMAASsJTYQAAAAASUVORK5CYII=',
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(Image), findsOneWidget);

    await tester.tap(find.text('Reportar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(reports.calls, 0);
    expect(find.byType(Image), findsOneWidget);

    await tester.tap(find.text('Reportar'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Reportar'));
    await tester.pumpAndSettle();
    expect(reports.calls, 1);
    expect(vm.fotoDelOtro, isNull);
    expect(find.byType(Image), findsNothing);

    reports.response.complete();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Inicio'), findsOneWidget);
    expect(notice, startsWith('Reporte enviado.'));
  });
}
