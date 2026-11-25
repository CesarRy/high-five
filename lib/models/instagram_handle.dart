/// E8-01: el usuario de Instagram que se comparte solo si ambos tocan «Conectar».
///
/// Se guarda sin «@» y en minúsculas (Instagram no distingue mayúsculas). Sigue las
/// reglas de Instagram: hasta 30 caracteres entre letras, números, «.» y «_», sin
/// empezar ni terminar en punto y sin dos puntos seguidos.
abstract final class InstagramHandle {
  static const int maxLength = 30;

  static final _allowed = RegExp(r'^[a-z0-9._]+$');

  /// Devuelve el usuario listo para guardar, o `null` si no es válido.
  static String? normalize(String input) {
    var value = input.trim().toLowerCase();
    if (value.startsWith('@')) value = value.substring(1);
    if (value.isEmpty || value.length > maxLength) return null;
    if (!_allowed.hasMatch(value)) return null;
    if (value.startsWith('.') || value.endsWith('.') || value.contains('..')) {
      return null;
    }
    return value;
  }

  /// Mensaje para el formulario, o `null` si el texto es válido.
  static String? validate(String input) {
    final value = input.trim();
    if (value.isEmpty || value == '@') return 'Escribe tu usuario.';
    if (normalize(value) == null) {
      return 'Solo letras, números, «.» y «_» (hasta $maxLength), '
          'sin «..» ni punto al inicio o al final.';
    }
    return null;
  }

  /// Cómo se muestra: siempre con «@».
  static String display(String handle) => '@$handle';
}
