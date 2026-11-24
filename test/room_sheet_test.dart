import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:high_five/app_theme.dart';
import 'package:high_five/repositories/user_preferences_repository.dart';
import 'package:high_five/services/preferences_service.dart';
import 'package:high_five/services/room_service.dart';
import 'package:high_five/viewmodels/room_viewmodel.dart';
import 'package:high_five/views/room_sheet.dart';

class _NoopPreferences implements PreferencesService {
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _NoopRoomService implements RoomService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  // Con el tema real: FilledButton usa ancho completo y dentro de una Row
  // rompía el layout (el panel no se dibujaba en el teléfono).
  testWidgets('E7: el panel de Sala se dibuja con el tema de la app', (tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final vm = RoomViewModel(
      service: _NoopRoomService(),
      preferences: UserPreferencesRepository(_NoopPreferences()),
    );
    await tester.pumpWidget(
      MaterialApp(theme: temaHighFive(), home: Scaffold(body: RoomSheet(vm: vm))),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Crear sala'), findsOneWidget);
    expect(find.text('Entrar'), findsOneWidget);
  });
}
