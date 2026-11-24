import 'package:flutter/material.dart';

/// E6: los intereses del perfil invisible. Se guardan solo en el teléfono y viajan
/// (por su `name`) únicamente con la solicitud de encuentro, para calcular afinidad.
enum Interest {
  musica('Música', Icons.music_note),
  cine('Cine', Icons.movie_outlined),
  viajes('Viajes', Icons.flight),
  videojuegos('Videojuegos', Icons.sports_esports),
  lectura('Lectura', Icons.menu_book),
  deportes('Deportes', Icons.sports_basketball),
  arte('Arte', Icons.palette_outlined),
  comida('Comida', Icons.restaurant);

  const Interest(this.label, this.icon);

  final String label;
  final IconData icon;

  /// Máximo de intereses que se pueden elegir.
  static const int max = 5;

  /// Convierte nombres guardados o recibidos en intereses; ignora los desconocidos.
  static List<Interest> fromNames(Iterable<Object?> names) => [
    for (final name in names)
      ...Interest.values.where((interest) => interest.name == name),
  ];
}
