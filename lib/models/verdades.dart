import 'package:cloud_firestore/cloud_firestore.dart';

/// Dos verdades y una mentira (`couples/{c}/verdades/{id}`): uno escribe
/// tres cosas sobre sí mismo, una de ellas falsa, y la pareja adivina
/// cuál es la mentira.
class Verdades {
  const Verdades({
    required this.id,
    required this.de,
    required this.frases,
    required this.mentira,
    this.estado = 'esperando',
    this.respuesta,
    this.creadaEn,
    this.cobros = const {},
  });

  static const maxFrase = 120;

  final String id;

  /// uid de quien las escribió.
  final String de;

  /// Las tres frases, en el orden en que se muestran.
  final List<String> frases;

  /// Cuál de las tres es la mentira (0, 1 o 2).
  final int mentira;

  /// 'esperando' (a que la pareja adivine) o 'terminada'.
  final String estado;

  /// La que eligió la pareja como mentira.
  final int? respuesta;

  final DateTime? creadaEn;

  /// Quién ya cobró sus pescaditos.
  final Map<String, Object?> cobros;

  bool get terminada => estado == 'terminada';

  /// ¿La pareja descubrió la mentira?
  bool get descubierta => respuesta == mentira;

  bool puedeCobrar(String uid) => terminada && !cobros.containsKey(uid);

  /// Cuántas mentiras descubrió cada uno en [partidas]: (las que
  /// descubrió [yo], las que descubrió la pareja).
  static (int, int) marcador(Iterable<Verdades> partidas, String yo) {
    var mias = 0, suyas = 0;
    for (final p in partidas) {
      if (!p.terminada || !p.descubierta) continue;
      if (p.de == yo) {
        suyas++;
      } else {
        mias++;
      }
    }
    return (mias, suyas);
  }

  static Verdades? fromDoc(DocumentSnapshot<Map<String, dynamic>> d) =>
      fromMap(d.id, d.data());

  static Verdades? fromMap(String id, Map<String, dynamic>? m) => switch (m) {
    {
      'de': final String de,
      'frases': final List f,
      'mentira': final num mentira,
    }
        when f.length == 3 && f.every((x) => x is String) =>
      Verdades(
        id: id,
        de: de,
        frases: f.cast<String>(),
        mentira: mentira.toInt(),
        estado: (m['estado'] as String?) ?? 'esperando',
        respuesta: (m['respuesta'] as num?)?.toInt(),
        creadaEn: (m['creadaEn'] as Timestamp?)?.toDate(),
        cobros: Map<String, Object?>.of(
          (m['cobros'] as Map?)?.cast() ?? const {},
        ),
      ),
    _ => null,
  };
}
