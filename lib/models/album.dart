import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

/// Una foto del álbum de la pared (`couples/{c}/album/{id}`): un JPG
/// chiquito y nítido, como el del cuadro de la sala.
class FotoAlbum {
  FotoAlbum({
    required this.id,
    required this.jpg,
    required this.de,
    this.en,
    this.pie = '',
  });

  /// Cuántas fotos caben en el álbum.
  static const maximo = 12;

  /// Lo más largo que puede ser el pie de foto.
  static const maxPie = 80;

  final String id;

  /// El JPG en base64 (ver `fotoParaCuadro`).
  final String jpg;

  /// uid de quien la puso.
  final String de;

  /// Cuándo la pusieron (null mientras se guarda).
  final DateTime? en;

  /// Lo que escribieron debajo ("Nuestro primer viaje").
  final String pie;

  late final Uint8List bytes = base64Decode(jpg);

  static FotoAlbum? fromDoc(DocumentSnapshot<Map<String, dynamic>> d) =>
      fromMap(d.id, d.data());

  static FotoAlbum? fromMap(String id, Map<String, dynamic>? m) => switch (m) {
    {'jpg': final String jpg, 'de': final String de} => FotoAlbum(
      id: id,
      jpg: jpg,
      de: de,
      en: (m['en'] as Timestamp?)?.toDate(),
      pie: (m['pie'] as String?) ?? '',
    ),
    _ => null,
  };
}
