import 'package:flutter_test/flutter_test.dart';
import 'package:high_five/services/location_service.dart';

void main() {
  test('celda: dos puntos a pocas cuadras caen en el mismo cuadro de ~5 km', () {
    // Dos lugares de Surco, a ~1 km entre sí.
    expect(
      LocationService.celdaDe(-12.0848, -76.9711),
      LocationService.celdaDe(-12.0900, -76.9780),
    );
    // Miraflores y el Callao: ~13 km, cuadros distintos.
    expect(
      LocationService.celdaDe(-12.1211, -77.0297),
      isNot(LocationService.celdaDe(-12.0566, -77.1181)),
    );
  });

  test('ciudad: quita «Departamento de» que Apple devuelve en Lima', () {
    expect(LocationService.limpiarCiudad('Departamento de Lima'), 'Lima');
    expect(LocationService.limpiarCiudad('Provincia de Arequipa'), 'Arequipa');
    expect(LocationService.limpiarCiudad('Tokio'), 'Tokio');
    expect(LocationService.limpiarCiudad('   '), isNull);
    expect(LocationService.limpiarCiudad(null), isNull);
  });
}
