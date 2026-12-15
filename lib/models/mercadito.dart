import 'casita.dart';

/// El mercadito de la cocina: si falta un ingrediente, se compra suelto
/// con pescaditos (un poco más caro que en la caja del repartidor, que
/// sigue siendo lo que más conviene).
///
/// Los precios también están en `firestore.rules` (`preciosMercado`): si
/// cambias uno aquí, cámbialo allá.
abstract final class Mercadito {
  /// Lo que se vende: todo menos lo que solo llega en sus fiestas (el
  /// pavo).
  static List<Ingrediente> get venden =>
      Ingrediente.values.where((i) => i.soloEn.isEmpty).toList();

  /// Cuántos pescaditos cuesta uno.
  static int precio(Ingrediente i) => switch (i) {
    Ingrediente.sal ||
    Ingrediente.leche ||
    Ingrediente.huevo ||
    Ingrediente.azucar ||
    Ingrediente.canela => 4,
    Ingrediente.queso ||
    Ingrediente.mantequilla ||
    Ingrediente.chocolate ||
    Ingrediente.miel ||
    Ingrediente.miso => 6,
    Ingrediente.carne ||
    Ingrediente.pollo ||
    Ingrediente.pescado ||
    Ingrediente.cuy ||
    Ingrediente.pavo => 8,
    // Lo del huerto: sembrarlo sale más barato, pero tarda.
    _ => 10,
  };
}

/// La oferta del día de la tienda: una cosa con descuento, la misma para
/// los dos celulares. El día es el de la hora universal (igual que la
/// palabra del día), así cambia a la vez para los dos aunque vivan en
/// países distintos.
abstract final class OfertaDelDia {
  /// Cuánto se descuenta (30 %).
  static const descuento = 30;

  /// "2026-12-13" (hora universal).
  static String dia([DateTime? ahora]) {
    final x = (ahora ?? DateTime.now()).toUtc();
    String dos(int n) => n.toString().padLeft(2, '0');
    return '${x.year}-${dos(x.month)}-${dos(x.day)}';
  }

  /// Lo que puede estar en oferta: lo que se compra en la tienda (no los
  /// cuartos, que se abren, ni lo muy barato).
  static List<Cosa> get candidatas => [
    for (final c in Catalogo.cosas)
      if (c.precio >= 20 && !c.esCuarto && !c.paraBebe) c,
  ];

  /// El precio con descuento, redondeado a 5.
  static int precio(Cosa c) {
    final p = (c.precio * (100 - descuento) / 100 / 5).round() * 5;
    return p < 5 ? 5 : p;
  }

  /// La oferta de [dia]. Se elige "al azar" (igual en los dos celulares) y,
  /// si ya la tienen, se abrió un cuarto que no tienen o no se vende hoy,
  /// pasa a la siguiente. Null si no queda nada que ofrecer.
  static Cosa? de(String dia, EstadoCasita estado, {DateTime? hoy}) {
    final lista = candidatas;
    if (lista.isEmpty) return null;
    var semilla = 11;
    for (final c in dia.codeUnits) {
      semilla = (semilla * 31 + c) & 0x7fffffff;
    }
    semilla = (semilla * 1103515245 + 12345) & 0x7fffffff;
    final inicio = (semilla >> 4) % lista.length;
    final cuando = hoy ?? DateTime.now();
    for (var k = 0; k < lista.length; k++) {
      final c = lista[(inicio + k) % lista.length];
      final repetible = c.esComida || c.semilla;
      if (!repetible && estado.tiene(c)) continue;
      if (c.lugar case final l? when !estado.abierto(l.cuarto)) continue;
      if (!c.aLaVenta(cuando)) continue;
      return c;
    }
    return null;
  }
}
