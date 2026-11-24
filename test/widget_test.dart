import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:high_five/views/welcome_view.dart';

void main() {
  // Sin red en los tests: las fuentes no se descargan.
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('E1-01: la bienvenida no pide cuenta y «Empezar» inicia', (
    tester,
  ) async {
    // Tamaño de un teléfono (la pantalla por defecto del test es 800×600).
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    var started = false;
    await tester.pumpWidget(
      MaterialApp(
        home: WelcomeView(
          onGetStarted: () async => started = true,
          isLoading: false,
        ),
      ),
    );

    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.byType(FilledButton));
    expect(started, isTrue);
  });
}
