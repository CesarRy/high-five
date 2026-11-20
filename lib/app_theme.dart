import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Paleta «señal nocturna» del diseño (canvas de Claude Design «High Five — rediseño»).
abstract final class Colores {
  static const fondo = Color(0xFF0C0C0D);
  static const superficie = Color(0xFF161618);
  static const superficieBaja = Color(0xFF141416);
  static const superficieAlta = Color(0xFF1C1C1F);
  static const linea = Color(0xFF26262A);
  static const lineaFuerte = Color(0xFF3A3A40);

  static const texto = Color(0xFFF4F1EC);
  static const textoSecundario = Color(0xFFA8A4A0);
  static const textoTenue = Color(0xFF8E8A85);

  /// El naranja de la marca. Lo que va encima se escribe oscuro: blanco sobre naranja no se lee.
  static const senal = Color(0xFFFF5A36);

  /// El choque, las salas y «Conectar».
  static const choque = Color(0xFFFFC83D);

  static const aviso = Color(0xFFFF8A65);
}

/// Tipografías: Bricolage Grotesque para títulos, Geist para texto y Geist Mono para lo exacto
/// (milisegundos, códigos de país y de sala).
abstract final class Tipos {
  static TextStyle titulo(double tamano, {Color color = Colores.texto}) =>
      GoogleFonts.bricolageGrotesque(
        fontSize: tamano,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.035 * tamano,
        height: 1,
        color: color,
      );

  static TextStyle texto(
      double tamano, {
        Color color = Colores.texto,
        FontWeight peso = FontWeight.w400,
      }) => GoogleFonts.geist(
    fontSize: tamano,
    fontWeight: peso,
    color: color,
    height: 1.4,
  );

  static TextStyle mono(
      double tamano, {
        Color color = Colores.texto,
        FontWeight peso = FontWeight.w500,
        double espaciado = 0,
      }) => GoogleFonts.geistMono(
    fontSize: tamano,
    fontWeight: peso,
    color: color,
    letterSpacing: espaciado,
  );

  /// Rótulo en mayúsculas espaciadas («ESTÁS EN LA SALA»).
  static TextStyle rotulo({Color color = Colores.senal}) =>
      mono(12, color: color, espaciado: 1.7);
}

ThemeData temaHighFive() {
  final base = ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: Colores.fondo,
    colorScheme: const ColorScheme.dark(
      primary: Colores.senal,
      onPrimary: Colores.fondo,
      secondary: Colores.choque,
      onSecondary: Colores.fondo,
      surface: Colores.superficie,
      onSurface: Colores.texto,
      error: Colores.aviso,
      outline: Colores.lineaFuerte,
    ),
  );
  return base.copyWith(
    // No GoogleFonts.geistTextTheme: en google_fonts 9 usa el TextTheme de `material_ui`,
    // que no es el de flutter/material.dart.
    textTheme: base.textTheme.apply(
      fontFamily: GoogleFonts.geist().fontFamily,
      bodyColor: Colores.texto,
      displayColor: Colores.texto,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colores.superficie,
      dragHandleColor: Colores.lineaFuerte,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Colores.senal,
        foregroundColor: Colores.fondo,
        disabledBackgroundColor: Colores.linea,
        minimumSize: const Size.fromHeight(56),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: Tipos.texto(16, peso: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Colores.texto,
        minimumSize: const Size.fromHeight(52),
        side: const BorderSide(color: Colores.lineaFuerte, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: Tipos.texto(15, peso: FontWeight.w600),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: Colores.textoSecundario,
        minimumSize: const Size(44, 44),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Colores.superficieAlta,
      contentTextStyle: Tipos.texto(14),
      behavior: SnackBarBehavior.floating,
    ),
  );
}