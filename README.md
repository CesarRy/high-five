# high_five

Trabajo grupal — Programación Móvil

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Reportar y bloquear

El reporte guarda solo el ID del encuentro y las dos sesiones anónimas. El veto se conserva durante la vida de esas sesiones para evitar otro encuentro entre ellas. Firebase guarda en privado el contador y las horas necesarias para aplicar el bloqueo de una hora. Tras vencer, el siguiente reporte de una sesión distinta inicia una nueva ronda.

Las reglas de `database.rules.json` deben estar publicadas en el Firebase que usa la app. Para verificar la épica en local, iniciar los emuladores de Auth y Database usando `firebase.emulator.json` y ejecutar `flutter test integration_test -d emulator-5554 --dart-define=EMU_HOST=10.0.2.2`.
