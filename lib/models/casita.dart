import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'festividades.dart';

export 'festividades.dart';

/// "Nuestra casita": la casa de los gatitos que la pareja decora con los
/// pescaditos que gana usando la app.
///
/// Todo el dibujo son CAPAS del mismo tamaño (80×104 píxeles, guardadas a
/// 640×832) con fondo transparente, una encima de otra. Para cambiar un
/// mueble basta con reemplazar su PNG en `assets/casita/` (ver
/// `assets/dibujos_editables/casita/`, con la plantilla y el generador).
class Casita {
  Casita._();

  /// Tamaño del dibujo en píxeles "de pixel art".
  static const ancho = 80.0;
  static const alto = 104.0;

  static String asset(String nombre) => 'assets/casita/$nombre.png';
  static const iconoPescadito = 'assets/casita/pescadito.png';
  static const regaloEnvuelto = 'assets/casita/regalo_envuelto.png';

  // ---- Cuántos pescaditos da cada cosa ----
  static const porPregunta = 10;
  static const porAnimo = 5;

  /// Completar la respiración guiada (una vez al día por persona).
  static const porRespirar = 8;
  static const porPomodoro = 10;
  static const porPomodoroJuntos = 15;

  /// Pomodoros por persona y por día que dan pescaditos.
  static const pomodorosPorDia = 4;

  /// Marcas en [EstadoCasita.capas]: ahí van los gatitos bebés (no son un
  /// PNG del tamaño del cuarto, se mueven).
  static const bebesPaseando = '#bebes';
  static const bebesDurmiendo = '#bebes_zz';

  /// Los que pasean más al fondo que los gatitos grandes (se dibujan
  /// detrás de ellos).
  static const bebesAtras = '#bebes_atras';

  /// Lo que cuesta mandar una carta sorpresa animada.
  static const precioCartaSorpresa = 30;

  /// Bonus de racha: 50 a los 7 días y 150 a los 30, 60, 90…
  static int porRacha(int meta) => meta == 7 ? 50 : 150;

  /// Cosas con dos dibujos que se turnan (`{id}_2`): los visitantes y los
  /// kois.
  static const animadas = {
    'pajarito_azul',
    'pajarito_canario',
    'pajarito_rosa',
    'pecera_pececito',
    'pecera_pareja',
    'pecera_koi',
    'estanque_koi',
    'estanque_koi_loto',
  };

  /// Cosas que se prenden de noche (tienen su halo `luz_{id}`).
  static const conLuz = {
    'lampara_pie',
    'lampara_guirnalda',
    'lampara_luna',
    'lampara_papel',
    'velador_lampara',
    'farol',
    'globo_aerostatico',
    'guirnalda_terraza',
    'farolitos_papel',
  };

  /// Tamaño de la foto pixelada del cuadro y dónde va (en la sala).
  static const fotoAncho = 14;
  static const fotoAlto = 12;
  static const fotoX = 50;
  static const fotoY = 21;

  /// La foto de verdad del cuadro: tamaño del JPG (misma forma que el
  /// hueco, 14 × 12) y largo máximo en base64 (lo revisan las reglas).
  static const fotoJpgAncho = 280;
  static const fotoJpgAlto = 240;
  static const maxFotoJpg = 60000;
}

/// Momento del día en la casita, según la hora real.
enum Momento {
  dia,
  tarde,
  noche;

  /// De 7 a 17 es de día, de 18 a 19 de tarde y de 20 a 6 de noche.
  static Momento de(DateTime t) => t.hour >= 20 || t.hour < 7
      ? noche
      : t.hour >= 18
      ? tarde
      : dia;
}

/// El cielo detrás de la casa en corte, según la hora real. Son PNG
/// reemplazables (`assets/casita/casa_cielo_<nombre>.png`, de 1376×1376
/// como el marco); ver `generar_cielo.py`.
enum Cielo {
  amanecer,
  dia,
  atardecer,
  noche;

  /// A las 6 amanece, de 7 a 17 es de día, a las 18 y 19 atardece y de 20
  /// a 5 es de noche (igual que [Momento], pero con amanecer).
  static Cielo de(DateTime t) => t.hour == 6
      ? amanecer
      : switch (Momento.de(t)) {
          Momento.dia => dia,
          Momento.tarde => atardecer,
          Momento.noche => noche,
        };

  String get asset => Casita.asset('casa_cielo_$name');
}

/// Cosas de pareja que hacen los gatitos grandes en algún cuarto. Los
/// dibujos son `escena_<nombre>_1.png` y `_2.png` (se van alternando),
/// encima de los gatitos sentados; ver `generar_escenas.py` y
/// `generar_rutina.py`. Las de la rutina del día (bañarse, comer, cocinar,
/// la siesta) tienen su hora fija; ver [EstadoCasita.escena].
enum Escena {
  drama(Cuarto.sala, 'viendo un drama'),
  ovillo(Cuarto.sala, 'jugando con un ovillo'),
  fideo(Cuarto.cocina, 'compartiendo un fideo'),
  lectura(Cuarto.dormitorio, 'leyendo un cuento'),
  burbujas(Cuarto.bano, 'jugando con burbujas'),
  picnic(Cuarto.jardin, 'de picnic'),
  pelotas(Cuarto.juegos, 'jugando con pelotitas'),
  huerto(Cuarto.huerto, 'regando el huerto'),
  besitos(Cuarto.sala, 'dándose besitos'),
  pintar(Cuarto.huerto, 'pintando un cuadro'),
  videojuegos(Cuarto.juegos, 'jugando videojuegos'),
  galletas(Cuarto.cocina, 'horneando galletas'),

  /// A las 21, en el jardín (si lo tienen; si no, siguen con su drama).
  estrellas(Cuarto.jardin, 'viendo las estrellas', libre: false),

  /// De madrugada: el naranja come en la cocina y el blanco duerme.
  medianoche(Cuarto.cocina, 'comiendo a medianoche', libre: false),

  // ---- La rutina del día ----
  /// En la tina, temprano.
  bano(Cuarto.bano, 'dándose un bañito', libre: false),
  desayuno(Cuarto.cocina, 'desayunando', libre: false),

  /// Uno cocina y el otro le ayuda picando (antes del almuerzo y la cena).
  cocinando(Cuarto.cocina, 'cocinando', libre: false),
  almuerzo(Cuarto.cocina, 'almorzando', libre: false),
  cena(Cuarto.cocina, 'cenando', libre: false),

  /// Donde duermen de noche (la cama o la camita), no siempre el dormitorio.
  siesta(Cuarto.dormitorio, 'durmiendo la siesta', libre: false);

  const Escena(this.cuarto, this.que, {this.libre = true});

  final Cuarto cuarto;

  /// "Los gatitos están …".
  final String que;

  /// ¿Puede tocar en cualquier rato libre del día? (Las de la rutina y la
  /// de medianoche tienen su hora.)
  final bool libre;

  /// La comida de esta escena (null si no es una comida).
  Comida? get comida => switch (this) {
    desayuno => Comida.desayuno,
    almuerzo => Comida.almuerzo,
    cena => Comida.cena,
    _ => null,
  };

  String capa(int tick) {
    final f = tick % 4 < 2 ? 1 : 2;
    return Casita.asset(switch (this) {
      bano => 'banando_$f',
      desayuno || almuerzo || cena => 'escena_comer_$f',
      cocinando => 'escena_cocinar_naranja_$f',
      siesta => 'zzz_cama_$f',
      _ => 'escena_${name}_$f',
    });
  }
}

/// Las tres comidas del día.
enum Comida {
  desayuno('pancito', 'pancito con leche', 'pescadito'),
  almuerzo('pescadito', 'pescadito', 'pescadito'),
  cena('fideos', 'fideos', 'tomate');

  const Comida(this.dibujo, this.nombre, this.picando);

  /// Lo que comen si no cocinaron nada del huerto: `plato_<dibujo>.png`.
  final String dibujo;
  final String nombre;

  /// Qué pica el que ayuda cuando cocinan esto: `picando_<x>_<gatito>.png`.
  final String picando;
}

/// Lo que se cosecha en el huerto (y se guarda en la despensa para
/// cocinar). [semilla] es el id de la [Cosa] que lo da.
enum Ingrediente {
  tomate('tomatera', 'tomate', 'tomates', '🍅'),
  choclo('maiz', 'mazorca de maíz', 'mazorcas de maíz', '🌽'),
  zanahoria('zanahorias', 'zanahoria', 'zanahorias', '🥕'),
  fresa('fresas', 'fresa', 'fresas', '🍓'),
  lechuga('lechugas', 'lechuga', 'lechugas', '🥬'),
  calabaza('calabazas', 'calabaza', 'calabazas', '🎃'),
  papa('papas', 'papa', 'papas', '🥔'),
  arveja('arvejas', 'arveja', 'arvejas', '🫛'),
  cebolla('cebollas', 'cebolla', 'cebollas', '🧅'),
  sandia('sandias', 'sandía', 'sandías', '🍉'),
  quinua('quinua', 'puñado de quinua', 'puñados de quinua', '🌾'),
  arandano('arandanos', 'arándano', 'arándanos', '🫐'),
  trigo('trigo', 'puñado de trigo', 'puñados de trigo', '🍞'),
  albahaca('albahaca', 'ramita de albahaca', 'ramitas de albahaca', '🌿'),
  pimiento('pimientos', 'pimiento', 'pimientos', '🫑'),
  arroz('arroz', 'puñado de arroz', 'puñados de arroz', '🍚'),
  ajo('ajos', 'ajo', 'ajos', '🧄'),
  palta('paltos', 'aguacate (palta)', 'aguacates (paltas)', '🥑'),
  berenjena('berenjenas', 'berenjena', 'berenjenas', '🍆'),
  pepino('pepinos', 'pepino', 'pepinos', '🥒'),
  aji('ajies', 'ají', 'ajíes', '🌶️'),
  frijol('frijoles', 'puñado de frijoles', 'puñados de frijoles', '🫘'),
  brocoli('brocolis', 'brócoli', 'brócolis', '🥦'),
  camote('camotes', 'camote', 'camotes', '🍠'),
  mani('mani', 'puñado de maní', 'puñados de maní', '🥜'),
  limon('limonero', 'limón', 'limones', '🍋'),
  durazno('duraznero', 'durazno', 'duraznos', '🍑'),

  // ---- Lo que no se siembra: lo trae el repartidor cada lunes ----
  sal('', 'pizca de sal', 'pizcas de sal', '🧂', caja: 4, siempre: true),
  leche('', 'litro de leche', 'litros de leche', '🥛', caja: 4, siempre: true),
  queso('', 'trozo de queso', 'trozos de queso', '🧀', caja: 5),
  carne('', 'trozo de carne', 'trozos de carne', '🥩', caja: 4),
  pollo('', 'presa de pollo', 'presas de pollo', '🍗', caja: 4),
  huevo('', 'huevo', 'huevos', '🥚', caja: 6, siempre: true),
  mantequilla(
    '',
    'barrita de mantequilla',
    'barritas de mantequilla',
    '🧈',
    caja: 3,
  ),
  azucar('', 'taza de azúcar', 'tazas de azúcar', '🍬', caja: 3),
  canela('', 'rama de canela', 'ramas de canela', '🪵', caja: 4, siempre: true),
  pescado('', 'pescado', 'pescados', '🐠', caja: 3),
  chocolate('', 'tableta de chocolate', 'tabletas de chocolate', '🍫', caja: 3),
  miel('', 'frasco de miel', 'frascos de miel', '🍯', caja: 2),
  miso('', 'cucharada de miso', 'cucharadas de miso', '🥣', caja: 3),
  cuy('', 'cuy', 'cuyes', '🐹', caja: 2),
  pavo(
    '',
    'pavo',
    'pavos',
    '🦃',
    caja: 2,
    soloEn: {Festividad.accionGracias, Festividad.navidad},
  );

  const Ingrediente(
    this.semilla,
    this.uno,
    this.varios,
    this.emoji, {
    this.caja = 0,
    this.siempre = false,
    this.soloEn = const {},
  });

  /// Id de la [Cosa] que se siembra para tenerlo (vacío si lo trae el
  /// repartidor).
  final String semilla;

  /// Lo más que trae el repartidor en una caja (0 si se siembra).
  final int caja;

  /// Lo básico que viene en todas las cajas (sal, leche, huevos).
  final bool siempre;

  /// Si no está vacío, el repartidor solo lo trae en la semana de estas
  /// fiestas (el pavo, en Acción de Gracias y Navidad).
  final Set<Festividad> soloEn;

  bool get delRepartidor => caja > 0;

  /// Lo que puede traer el repartidor.
  static List<Ingrediente> get basicos =>
      values.where((i) => i.delRepartidor).toList();

  final String uno;
  final String varios;
  final String emoji;

  /// Cuántos dan al recogerlos.
  static const porCosecha = 3;

  static Ingrediente? deSemilla(String cosaId) {
    for (final i in values) {
      if (i.semilla.isNotEmpty && i.semilla == cosaId) return i;
    }
    return null;
  }

  /// Para el botón: "Recoger tomates", "Recoger quinua".
  String get alRecoger => switch (this) {
    quinua || trigo || arroz || albahaca => name,
    _ => varios,
  };

  /// "1 tomate", "3 tomates".
  String cuantos(int n) => '$n ${n == 1 ? uno : varios}';
}

/// El repartidor llega cada lunes con una caja de lo que no se siembra
/// (sal, leche, queso…) para cocinar las recetas. Se calcula en el celular:
/// la semana se identifica por la fecha de su lunes ("2026-11-23") y se
/// guarda en `estado.reparto` cuando la pareja recibe la caja.
///
/// La caja cambia cada semana (siempre la misma para la misma semana, en
/// los dos celulares), trae sí o sí lo que se les acabó y, en Acción de
/// Gracias y Navidad, también pavo.
abstract final class Repartidor {
  /// Lo que se le paga por la caja (pescaditos del monedero de los dos).
  static const precio = 60;

  /// Al menos cuántas cosas distintas trae.
  static const minimoDeCosas = 7;

  /// El lunes de la semana de [hoy], como "yyyy-MM-dd".
  static String semana(DateTime hoy) {
    final lunes = DateTime(hoy.year, hoy.month, hoy.day - (hoy.weekday - 1));
    String dos(int n) => n.toString().padLeft(2, '0');
    return '${lunes.year}-${dos(lunes.month)}-${dos(lunes.day)}';
  }

  /// Las fiestas que caen en algún día de esa semana.
  static Set<Festividad> fiestasDe(String semana) {
    final lunes = DateTime.parse(semana);
    return {
      for (var d = 0; d < 7; d++)
        for (final f in Festividad.values)
          if (f.activaEn(DateTime(lunes.year, lunes.month, lunes.day + d)) !=
              null)
            f,
    };
  }

  /// Lo que trae la caja de [semana]: `{sal: 3, queso: 5, …}`. Con
  /// [despensa] (`{tomate: 3}`) trae al menos 2 de lo que se les acabó.
  static Map<Ingrediente, int> cajaPara(
    String semana, {
    Map<String, int> despensa = const {},
  }) {
    // Números "al azar" que salen iguales en todos los celulares.
    var semilla = 7;
    for (final c in semana.codeUnits) {
      semilla = (semilla * 31 + c) & 0x7fffffff;
    }
    int azar(int n) {
      semilla = (semilla * 1103515245 + 12345) & 0x7fffffff;
      return (semilla >> 8) % n;
    }

    final fiestas = fiestasDe(semana);
    final caja = <Ingrediente, int>{};
    for (final i in Ingrediente.basicos) {
      if (i.soloEn.isNotEmpty && !i.soloEn.any(fiestas.contains)) continue;
      final tirada = azar(i.caja + 3); // 0..caja+2: a veces no viene.
      var n = tirada > i.caja ? 0 : tirada;
      if (i.siempre || i.soloEn.isNotEmpty) n = n < 2 ? 2 : n;
      if ((despensa[i.name] ?? 0) == 0 && n < 2) n = 2;
      caja[i] = n;
    }
    // Que no venga casi vacía.
    for (final i in caja.keys.toList()) {
      if (caja.values.where((n) => n > 0).length >= minimoDeCosas) break;
      if (caja[i] == 0) caja[i] = 2;
    }
    caja.removeWhere((_, n) => n == 0);
    return caja;
  }

  /// "🧂 4 · 🥛 4 · 🧀 5…"
  static String contenido(Map<Ingrediente, int> caja) =>
      [for (final e in caja.entries) '${e.key.emoji} ${e.value}'].join(' · ');
}

/// Lo que cocinan con lo del huerto. El dibujo es `plato_<dibujo>.png`.
enum Receta {
  sopaTomate(
    'sopa_tomate',
    'sopa de tomate',
    {Ingrediente.tomate: 2, Ingrediente.sal: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  ensalada(
    'ensalada',
    'ensalada',
    {Ingrediente.lechuga: 1, Ingrediente.tomate: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  choclo(
    'choclo',
    'maíz con mantequilla',
    {Ingrediente.choclo: 2, Ingrediente.mantequilla: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  cremaCalabaza(
    'sopa_calabaza',
    'crema de calabaza',
    {Ingrediente.calabaza: 1, Ingrediente.leche: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  pastelZanahoria(
    'pastel_zanahoria',
    'pastel de zanahoria',
    {Ingrediente.zanahoria: 2, Ingrediente.huevo: 1, Ingrediente.azucar: 1},
    {Comida.desayuno},
  ),
  batidoFresa(
    'batido_fresa',
    'batido de fresa',
    {Ingrediente.fresa: 2, Ingrediente.leche: 1},
    {Comida.desayuno},
  ),
  papasFritas(
    'papas_fritas',
    'papas fritas',
    {Ingrediente.papa: 2, Ingrediente.sal: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  sopaQuinua(
    'sopa_quinua',
    'sopa de quinua',
    {Ingrediente.quinua: 1, Ingrediente.papa: 1, Ingrediente.sal: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  guisoArvejas(
    'guiso_arvejas',
    'guiso de arvejas',
    {Ingrediente.arveja: 2, Ingrediente.cebolla: 1, Ingrediente.carne: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  tortillaPapa(
    'tortilla_papa',
    'tortilla de papa',
    {Ingrediente.papa: 1, Ingrediente.cebolla: 1, Ingrediente.huevo: 2},
    {Comida.almuerzo, Comida.cena},
  ),
  pastelChoclo(
    'pastel_choclo',
    'pastel de maíz',
    {Ingrediente.choclo: 2, Ingrediente.cebolla: 1, Ingrediente.carne: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  pizzaTomate(
    'pizza_tomate',
    'pizza de tomate',
    {Ingrediente.tomate: 2, Ingrediente.cebolla: 1, Ingrediente.queso: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  jugoSandia(
    'jugo_sandia',
    'jugo de sandía',
    {Ingrediente.sandia: 1},
    {Comida.desayuno},
  ),
  panquequesArandanos(
    'panqueques_arandanos',
    'panqueques con arándanos',
    {Ingrediente.arandano: 2, Ingrediente.huevo: 1, Ingrediente.leche: 1},
    {Comida.desayuno},
  ),
  ensaladaFrutas(
    'ensalada_frutas',
    'ensalada de frutas',
    {Ingrediente.fresa: 1, Ingrediente.sandia: 1, Ingrediente.arandano: 1},
    {Comida.desayuno},
  ),
  dumplings(
    'dumplings',
    'dumplings',
    {
      Ingrediente.cebolla: 1,
      Ingrediente.zanahoria: 1,
      Ingrediente.lechuga: 1,
      Ingrediente.carne: 1,
    },
    {Comida.almuerzo, Comida.cena},
  ),
  ensaladaQuinua(
    'ensalada_quinua',
    'ensalada de quinua',
    {Ingrediente.quinua: 1, Ingrediente.tomate: 1, Ingrediente.cebolla: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  purePapas(
    'pure_papas',
    'puré de papas',
    {Ingrediente.papa: 2, Ingrediente.leche: 1, Ingrediente.mantequilla: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  sopaVerduras(
    'sopa_verduras',
    'sopa de verduras',
    {Ingrediente.zanahoria: 1, Ingrediente.papa: 1, Ingrediente.arveja: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  smoothieArandanos(
    'smoothie_arandanos',
    'smoothie de arándanos',
    {Ingrediente.arandano: 1, Ingrediente.fresa: 1, Ingrediente.leche: 1},
    {Comida.desayuno},
  ),
  kimchi(
    'kimchi',
    'kimchi',
    {Ingrediente.lechuga: 2, Ingrediente.cebolla: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  cuy(
    'cuy',
    'cuy con papas',
    {Ingrediente.papa: 2, Ingrediente.choclo: 1, Ingrediente.cuy: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  // ---- Sopas ----
  minestrone(
    'minestrone',
    'minestrone',
    {Ingrediente.tomate: 1, Ingrediente.arveja: 1, Ingrediente.zanahoria: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  sopaCebolla(
    'sopa_cebolla',
    'sopa de cebolla',
    {Ingrediente.cebolla: 2, Ingrediente.trigo: 1, Ingrediente.queso: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  sopaPollo(
    'sopa_pollo',
    'sopa de pollo',
    {
      Ingrediente.papa: 1,
      Ingrediente.choclo: 1,
      Ingrediente.zanahoria: 1,
      Ingrediente.pollo: 1,
    },
    {Comida.almuerzo, Comida.cena},
  ),
  sopaFideo(
    'sopa_fideo',
    'sopa de fideo',
    {Ingrediente.trigo: 1, Ingrediente.zanahoria: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  cremaVerduras(
    'crema_verduras',
    'crema de verduras',
    {Ingrediente.zanahoria: 1, Ingrediente.arveja: 1, Ingrediente.papa: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  sopaMiso(
    'sopa_miso',
    'sopa miso',
    {Ingrediente.cebolla: 1, Ingrediente.lechuga: 1, Ingrediente.miso: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  cremaZanahoria(
    'crema_zanahoria',
    'crema de zanahoria',
    {Ingrediente.zanahoria: 2},
    {Comida.almuerzo, Comida.cena},
  ),
  sopaAjo(
    'sopa_ajo',
    'sopa de ajo',
    {Ingrediente.ajo: 2, Ingrediente.trigo: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  // ---- Famosas del mundo ----
  pizzaMargarita(
    'pizza_margarita',
    'pizza margarita',
    {
      Ingrediente.trigo: 1,
      Ingrediente.tomate: 1,
      Ingrediente.albahaca: 1,
      Ingrediente.queso: 1,
    },
    {Comida.almuerzo, Comida.cena},
  ),
  paella(
    'paella',
    'paella',
    {
      Ingrediente.arroz: 2,
      Ingrediente.pimiento: 1,
      Ingrediente.arveja: 1,
      Ingrediente.pollo: 1,
    },
    {Comida.almuerzo, Comida.cena},
  ),
  lasana(
    'lasana',
    'lasaña',
    {
      Ingrediente.trigo: 1,
      Ingrediente.tomate: 2,
      Ingrediente.cebolla: 1,
      Ingrediente.carne: 1,
      Ingrediente.queso: 1,
    },
    {Comida.almuerzo, Comida.cena},
  ),
  espaguetisPesto(
    'espaguetis_pesto',
    'espaguetis al pesto',
    {
      Ingrediente.trigo: 1,
      Ingrediente.albahaca: 2,
      Ingrediente.ajo: 1,
      Ingrediente.queso: 1,
    },
    {Comida.almuerzo, Comida.cena},
  ),
  risotto(
    'risotto',
    'risotto',
    {
      Ingrediente.arroz: 2,
      Ingrediente.cebolla: 1,
      Ingrediente.queso: 1,
      Ingrediente.mantequilla: 1,
    },
    {Comida.almuerzo, Comida.cena},
  ),
  guacamole(
    'guacamole',
    'guacamole con totopos',
    {Ingrediente.palta: 2, Ingrediente.tomate: 1, Ingrediente.cebolla: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  ratatouille(
    'ratatouille',
    'ratatouille',
    {Ingrediente.berenjena: 1, Ingrediente.pimiento: 1, Ingrediente.tomate: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  arrozFrito(
    'arroz_frito',
    'arroz frito chino',
    {
      Ingrediente.arroz: 1,
      Ingrediente.arveja: 1,
      Ingrediente.zanahoria: 1,
      Ingrediente.huevo: 1,
    },
    {Comida.almuerzo, Comida.cena},
  ),
  gazpacho(
    'gazpacho',
    'gazpacho',
    {Ingrediente.tomate: 2, Ingrediente.pimiento: 1, Ingrediente.ajo: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  bibimbap(
    'bibimbap',
    'bibimbap',
    {
      Ingrediente.arroz: 1,
      Ingrediente.zanahoria: 1,
      Ingrediente.lechuga: 1,
      Ingrediente.huevo: 1,
    },
    {Comida.almuerzo, Comida.cena},
  ),
  curryCalabaza(
    'curry_calabaza',
    'curry de calabaza',
    {Ingrediente.calabaza: 1, Ingrediente.arroz: 1, Ingrediente.ajo: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  panAjo(
    'pan_ajo',
    'pan de ajo',
    {Ingrediente.trigo: 1, Ingrediente.ajo: 1, Ingrediente.mantequilla: 1},
    {Comida.desayuno},
  ),
  crepasFresa(
    'crepas_fresa',
    'crepas con fresa',
    {
      Ingrediente.trigo: 1,
      Ingrediente.fresa: 2,
      Ingrediente.huevo: 1,
      Ingrediente.leche: 1,
    },
    {Comida.desayuno},
  ),
  tostadaPalta(
    'tostada_palta',
    'tostada de aguacate (palta)',
    {Ingrediente.trigo: 1, Ingrediente.palta: 1, Ingrediente.sal: 1},
    {Comida.desayuno},
  ),
  // ---- Del mundo, con el huerto y el repartidor ----
  huevosRancheros(
    'huevos_rancheros',
    'huevos rancheros',
    {Ingrediente.tomate: 1, Ingrediente.pimiento: 1, Ingrediente.huevo: 2},
    {Comida.desayuno},
  ),
  shakshuka(
    'shakshuka',
    'shakshuka',
    {Ingrediente.tomate: 2, Ingrediente.pimiento: 1, Ingrediente.huevo: 2},
    {Comida.desayuno},
  ),
  panFrances(
    'pan_frances',
    'pan francés con canela',
    {
      Ingrediente.trigo: 1,
      Ingrediente.huevo: 1,
      Ingrediente.leche: 1,
      Ingrediente.canela: 1,
    },
    {Comida.desayuno},
  ),
  wafflesFresa(
    'waffles_fresa',
    'waffles con fresa',
    {
      Ingrediente.trigo: 1,
      Ingrediente.fresa: 1,
      Ingrediente.huevo: 1,
      Ingrediente.mantequilla: 1,
    },
    {Comida.desayuno},
  ),
  congee(
    'congee',
    'congee (sopita de arroz)',
    {Ingrediente.arroz: 1, Ingrediente.cebolla: 1, Ingrediente.pollo: 1},
    {Comida.desayuno},
  ),
  padThai(
    'pad_thai',
    'pad thai',
    {
      Ingrediente.arroz: 1,
      Ingrediente.cebolla: 1,
      Ingrediente.huevo: 1,
      Ingrediente.pollo: 1,
    },
    {Comida.almuerzo, Comida.cena},
  ),
  polloTeriyaki(
    'pollo_teriyaki',
    'pollo teriyaki con arroz',
    {
      Ingrediente.arroz: 1,
      Ingrediente.ajo: 1,
      Ingrediente.pollo: 1,
      Ingrediente.azucar: 1,
    },
    {Comida.almuerzo, Comida.cena},
  ),
  ramen(
    'ramen',
    'ramen',
    {
      Ingrediente.trigo: 1,
      Ingrediente.cebolla: 1,
      Ingrediente.huevo: 1,
      Ingrediente.carne: 1,
      Ingrediente.miso: 1,
    },
    {Comida.almuerzo, Comida.cena},
  ),
  goulash(
    'goulash',
    'goulash',
    {
      Ingrediente.papa: 1,
      Ingrediente.pimiento: 1,
      Ingrediente.cebolla: 1,
      Ingrediente.carne: 1,
    },
    {Comida.almuerzo, Comida.cena},
  ),
  pescadoPapas(
    'pescado_papas',
    'pescado con papas fritas',
    {Ingrediente.papa: 2, Ingrediente.trigo: 1, Ingrediente.pescado: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  ceviche(
    'ceviche',
    'ceviche',
    {
      Ingrediente.cebolla: 1,
      Ingrediente.choclo: 1,
      Ingrediente.pescado: 1,
      Ingrediente.sal: 1,
    },
    {Comida.almuerzo, Comida.cena},
  ),
  enchiladas(
    'enchiladas',
    'enchiladas de pollo',
    {
      Ingrediente.choclo: 1,
      Ingrediente.tomate: 1,
      Ingrediente.pollo: 1,
      Ingrediente.queso: 1,
    },
    {Comida.almuerzo, Comida.cena},
  ),
  moussaka(
    'moussaka',
    'moussaka',
    {
      Ingrediente.berenjena: 1,
      Ingrediente.papa: 1,
      Ingrediente.carne: 1,
      Ingrediente.queso: 1,
    },
    {Comida.almuerzo, Comida.cena},
  ),
  quiche(
    'quiche',
    'quiche de verduras',
    {
      Ingrediente.trigo: 1,
      Ingrediente.pimiento: 1,
      Ingrediente.huevo: 2,
      Ingrediente.queso: 1,
    },
    {Comida.almuerzo, Comida.cena},
  ),
  tartaFresa(
    'tarta_fresa',
    'tarta de fresa',
    {
      Ingrediente.fresa: 2,
      Ingrediente.trigo: 1,
      Ingrediente.azucar: 1,
      Ingrediente.mantequilla: 1,
    },
    {Comida.desayuno},
    postre: true,
  ),
  pieCalabaza(
    'pie_calabaza_receta',
    'pie de calabaza',
    {
      Ingrediente.calabaza: 1,
      Ingrediente.trigo: 1,
      Ingrediente.azucar: 1,
      Ingrediente.huevo: 1,
    },
    {Comida.desayuno},
    postre: true,
  ),
  brownies(
    'brownies',
    'brownies',
    {
      Ingrediente.trigo: 1,
      Ingrediente.chocolate: 2,
      Ingrediente.huevo: 1,
      Ingrediente.azucar: 1,
    },
    {Comida.desayuno},
    postre: true,
  ),
  mochiFresa(
    'mochi_fresa',
    'mochi de fresa',
    {Ingrediente.arroz: 2, Ingrediente.fresa: 1, Ingrediente.azucar: 1},
    {Comida.desayuno},
    postre: true,
  ),
  heladoSandia(
    'helado_sandia',
    'helado de sandía',
    {Ingrediente.sandia: 1, Ingrediente.leche: 1, Ingrediente.azucar: 1},
    {Comida.desayuno},
    postre: true,
  ),
  // ---- Con lo que trae el repartidor ----
  sushi(
    'sushi',
    'sushi',
    {Ingrediente.arroz: 2, Ingrediente.palta: 1, Ingrediente.pescado: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  pescadoArroz(
    'pescado_arroz',
    'pescado al ajo con arroz',
    {Ingrediente.arroz: 1, Ingrediente.ajo: 1, Ingrediente.pescado: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  galletasChocolate(
    'galletas_chocolate',
    'galletas con chispas de chocolate',
    {
      Ingrediente.trigo: 1,
      Ingrediente.mantequilla: 1,
      Ingrediente.azucar: 1,
      Ingrediente.chocolate: 1,
    },
    {Comida.desayuno},
  ),
  fresasChocolate(
    'fresas_chocolate',
    'fresas con chocolate',
    {Ingrediente.fresa: 2, Ingrediente.chocolate: 1},
    {Comida.desayuno},
  ),
  tostadasMiel(
    'tostadas_miel',
    'tostadas con miel',
    {Ingrediente.trigo: 1, Ingrediente.mantequilla: 1, Ingrediente.miel: 1},
    {Comida.desayuno},
  ),
  rollosCanela(
    'rollos_canela',
    'rollos de canela',
    {
      Ingrediente.trigo: 1,
      Ingrediente.canela: 1,
      Ingrediente.mantequilla: 1,
      Ingrediente.azucar: 1,
    },
    {Comida.desayuno},
  ),
  rollosCanelaGlaseado(
    'rollos_canela_glaseado',
    'rollos de canela con glaseado de queso',
    {
      Ingrediente.trigo: 1,
      Ingrediente.canela: 1,
      Ingrediente.mantequilla: 1,
      Ingrediente.azucar: 1,
      Ingrediente.queso: 1,
    },
    {Comida.desayuno},
  ),
  rollosCanelaChocolate(
    'rollos_canela_chocolate',
    'rollos de canela con chocolate',
    {
      Ingrediente.trigo: 1,
      Ingrediente.canela: 1,
      Ingrediente.mantequilla: 1,
      Ingrediente.chocolate: 1,
    },
    {Comida.desayuno},
  ),
  rollosCanelaMiel(
    'rollos_canela_miel',
    'rollos de canela con miel',
    {
      Ingrediente.trigo: 1,
      Ingrediente.canela: 1,
      Ingrediente.mantequilla: 1,
      Ingrediente.miel: 1,
    },
    {Comida.desayuno},
  ),
  rollosCanelaCalabaza(
    'rollos_canela_calabaza',
    'rollos de canela y calabaza',
    {
      Ingrediente.calabaza: 1,
      Ingrediente.trigo: 1,
      Ingrediente.canela: 1,
      Ingrediente.mantequilla: 1,
      Ingrediente.azucar: 1,
    },
    {Comida.desayuno},
  ),
  rollosCanelaFresa(
    'rollos_canela_fresa',
    'rollos de canela con fresas',
    {
      Ingrediente.fresa: 2,
      Ingrediente.trigo: 1,
      Ingrediente.canela: 1,
      Ingrediente.mantequilla: 1,
      Ingrediente.azucar: 1,
    },
    {Comida.desayuno},
  ),
  rollosCanelaArandano(
    'rollos_canela_arandano',
    'rollos de canela con arándanos',
    {
      Ingrediente.arandano: 2,
      Ingrediente.trigo: 1,
      Ingrediente.canela: 1,
      Ingrediente.mantequilla: 1,
      Ingrediente.azucar: 1,
    },
    {Comida.desayuno},
  ),
  galletas(
    'galletas',
    'galletitas de mantequilla',
    {Ingrediente.trigo: 1, Ingrediente.mantequilla: 1, Ingrediente.azucar: 1},
    {Comida.desayuno},
  ),
  arrozLeche(
    'arroz_leche',
    'arroz con leche',
    {
      Ingrediente.arroz: 1,
      Ingrediente.leche: 1,
      Ingrediente.azucar: 1,
      Ingrediente.canela: 1,
    },
    {Comida.desayuno},
  ),
  omelette(
    'omelette',
    'omelette de verduras',
    {Ingrediente.pimiento: 1, Ingrediente.cebolla: 1, Ingrediente.huevo: 2},
    {Comida.desayuno},
  ),
  pizzaCuatroQuesos(
    'pizza_cuatro_quesos',
    'pizza cuatro quesos',
    {Ingrediente.trigo: 1, Ingrediente.queso: 3},
    {Comida.almuerzo, Comida.cena},
  ),
  pizzaPepperoni(
    'pizza_pepperoni',
    'pizza de pepperoni',
    {
      Ingrediente.trigo: 1,
      Ingrediente.tomate: 1,
      Ingrediente.carne: 1,
      Ingrediente.queso: 1,
    },
    {Comida.almuerzo, Comida.cena},
  ),
  pizzaVegetariana(
    'pizza_vegetariana',
    'pizza vegetariana',
    {
      Ingrediente.trigo: 1,
      Ingrediente.pimiento: 1,
      Ingrediente.cebolla: 1,
      Ingrediente.queso: 1,
    },
    {Comida.almuerzo, Comida.cena},
  ),
  pizzaPollo(
    'pizza_pollo',
    'pizza de pollo con maíz',
    {
      Ingrediente.trigo: 1,
      Ingrediente.choclo: 1,
      Ingrediente.pollo: 1,
      Ingrediente.queso: 1,
    },
    {Comida.almuerzo, Comida.cena},
  ),
  pizzaAjo(
    'pizza_ajo',
    'pizza blanca de ajo',
    {Ingrediente.trigo: 1, Ingrediente.ajo: 1, Ingrediente.queso: 2},
    {Comida.almuerzo, Comida.cena},
  ),
  pizzaBerenjena(
    'pizza_berenjena',
    'pizza de berenjena',
    {
      Ingrediente.trigo: 1,
      Ingrediente.berenjena: 1,
      Ingrediente.tomate: 1,
      Ingrediente.queso: 1,
    },
    {Comida.almuerzo, Comida.cena},
  ),
  hamburguesa(
    'hamburguesa',
    'hamburguesa casera',
    {
      Ingrediente.trigo: 1,
      Ingrediente.lechuga: 1,
      Ingrediente.tomate: 1,
      Ingrediente.carne: 1,
    },
    {Comida.almuerzo, Comida.cena},
  ),
  macarronesQueso(
    'macarrones_queso',
    'macarrones con queso',
    {Ingrediente.trigo: 1, Ingrediente.queso: 2, Ingrediente.leche: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  tacos(
    'tacos',
    'tacos',
    {
      Ingrediente.choclo: 1,
      Ingrediente.tomate: 1,
      Ingrediente.cebolla: 1,
      Ingrediente.carne: 1,
    },
    {Comida.almuerzo, Comida.cena},
  ),
  polloHorno(
    'pollo_horno',
    'pollo al horno con papas',
    {Ingrediente.papa: 2, Ingrediente.ajo: 1, Ingrediente.pollo: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  // ---- Solo en su fiesta ----
  pavo(
    'pavo',
    'pavo al horno',
    {
      Ingrediente.papa: 1,
      Ingrediente.zanahoria: 1,
      Ingrediente.cebolla: 1,
      Ingrediente.mantequilla: 1,
      Ingrediente.pavo: 1,
    },
    {Comida.almuerzo, Comida.cena},
    fiestas: {Festividad.accionGracias, Festividad.navidad},
  ),
  picana(
    'picana',
    'picana navideña',
    {
      Ingrediente.choclo: 1,
      Ingrediente.papa: 1,
      Ingrediente.zanahoria: 1,
      Ingrediente.carne: 1,
      Ingrediente.pollo: 1,
    },
    {Comida.almuerzo, Comida.cena},
    fiestas: {Festividad.navidad},
  ),
  fideosLargaVida(
    'fideos_larga_vida',
    'fideos de larga vida',
    {Ingrediente.cebolla: 1, Ingrediente.lechuga: 1},
    {Comida.almuerzo, Comida.cena},
    fiestas: {Festividad.anioNuevoChino},
  ),
  // ---- Del Recetario de Navidad (se compra en la tienda en diciembre) ----
  galletasJengibre(
    'galletas_jengibre',
    'galletas de jengibre',
    {
      Ingrediente.trigo: 1,
      Ingrediente.azucar: 1,
      Ingrediente.mantequilla: 1,
      Ingrediente.canela: 1,
    },
    {Comida.desayuno},
    fiestas: {Festividad.navidad},
    recetario: 'recetario_navidad',
  ),
  galletasNavidad(
    'galletas_navidad',
    'galletas navideñas decoradas',
    {Ingrediente.trigo: 1, Ingrediente.azucar: 2, Ingrediente.huevo: 1},
    {Comida.desayuno},
    fiestas: {Festividad.navidad},
    recetario: 'recetario_navidad',
  ),
  troncoNavidad(
    'tronco_navidad',
    'tronco de Navidad',
    {
      Ingrediente.trigo: 1,
      Ingrediente.huevo: 2,
      Ingrediente.azucar: 1,
      Ingrediente.leche: 1,
    },
    {Comida.cena},
    fiestas: {Festividad.navidad},
    recetario: 'recetario_navidad',
  ),
  ponche(
    'ponche_frutas',
    'ponche navideño de frutas',
    {
      Ingrediente.fresa: 1,
      Ingrediente.arandano: 1,
      Ingrediente.canela: 1,
      Ingrediente.azucar: 1,
    },
    {Comida.desayuno},
    fiestas: {Festividad.navidad},
    recetario: 'recetario_navidad',
  ),
  panNavidad(
    'pan_navidad',
    'pan dulce de Navidad',
    {
      Ingrediente.trigo: 1,
      Ingrediente.arandano: 1,
      Ingrediente.mantequilla: 1,
      Ingrediente.azucar: 1,
    },
    {Comida.desayuno},
    fiestas: {Festividad.navidad},
    recetario: 'recetario_navidad',
  ),
  asadoNavidad(
    'asado_navidad',
    'asado navideño con papas',
    {Ingrediente.papa: 2, Ingrediente.ajo: 1, Ingrediente.carne: 2},
    {Comida.almuerzo, Comida.cena},
    fiestas: {Festividad.navidad},
    recetario: 'recetario_navidad',
  ),
  // ---- Del Recetario de Año Nuevo chino ----
  rollitosPrimavera(
    'rollitos_primavera',
    'rollitos primavera',
    {
      Ingrediente.trigo: 1,
      Ingrediente.zanahoria: 1,
      Ingrediente.lechuga: 1,
      Ingrediente.carne: 1,
    },
    {Comida.almuerzo, Comida.cena},
    fiestas: {Festividad.anioNuevoChino},
    recetario: 'recetario_anio_nuevo_chino',
  ),
  tangyuan(
    'tangyuan',
    'tangyuan (bolitas de arroz dulces)',
    {Ingrediente.arroz: 2, Ingrediente.azucar: 1},
    {Comida.desayuno},
    fiestas: {Festividad.anioNuevoChino},
    recetario: 'recetario_anio_nuevo_chino',
  ),
  nianGao(
    'nian_gao_receta',
    'nian gao (pastel de arroz de año nuevo)',
    {Ingrediente.arroz: 2, Ingrediente.azucar: 1, Ingrediente.huevo: 1},
    {Comida.desayuno},
    fiestas: {Festividad.anioNuevoChino},
    recetario: 'recetario_anio_nuevo_chino',
  ),
  polloAjo(
    'pollo_ajo',
    'pollo entero con ajo (para la buena suerte)',
    {Ingrediente.ajo: 2, Ingrediente.cebolla: 1, Ingrediente.pollo: 2},
    {Comida.almuerzo, Comida.cena},
    fiestas: {Festividad.anioNuevoChino},
    recetario: 'recetario_anio_nuevo_chino',
  ),
  // ---- Del Recetario del Bote del Dragón ----
  zongziSalado(
    'zongzi_salado',
    'zongzi de carne',
    {Ingrediente.arroz: 2, Ingrediente.carne: 1, Ingrediente.sal: 1},
    {Comida.almuerzo, Comida.cena},
    fiestas: {Festividad.barcoDragon},
    recetario: 'recetario_bote_dragon',
  ),
  zongziDulce(
    'zongzi_dulce',
    'zongzi dulce',
    {Ingrediente.arroz: 2, Ingrediente.arandano: 1, Ingrediente.azucar: 1},
    {Comida.desayuno},
    fiestas: {Festividad.barcoDragon},
    recetario: 'recetario_bote_dragon',
  ),
  huevosTe(
    'huevos_te',
    'huevos al té',
    {Ingrediente.cebolla: 1, Ingrediente.huevo: 3, Ingrediente.sal: 1},
    {Comida.desayuno},
    fiestas: {Festividad.barcoDragon},
    recetario: 'recetario_bote_dragon',
  ),
  // ---- Del Recetario del Medio Otoño ----
  pastelesLuna(
    'pasteles_luna',
    'pasteles de luna',
    {
      Ingrediente.trigo: 1,
      Ingrediente.azucar: 1,
      Ingrediente.huevo: 1,
      Ingrediente.mantequilla: 1,
    },
    {Comida.desayuno},
    fiestas: {Festividad.medioOtono},
    recetario: 'recetario_medio_otono',
  ),
  pastelesLunaFresa(
    'pasteles_luna_fresa',
    'pasteles de luna de fresa',
    {Ingrediente.trigo: 1, Ingrediente.fresa: 2, Ingrediente.azucar: 1},
    {Comida.desayuno},
    fiestas: {Festividad.medioOtono},
    recetario: 'recetario_medio_otono',
  ),
  calabazaDulce(
    'calabaza_dulce',
    'calabaza dulce al vapor',
    {Ingrediente.calabaza: 1, Ingrediente.azucar: 1},
    {Comida.almuerzo, Comida.cena},
    fiestas: {Festividad.medioOtono},
    recetario: 'recetario_medio_otono',
  ),
  polloOsmanto(
    'pollo_osmanto',
    'pollo con flores de osmanto',
    {Ingrediente.cebolla: 1, Ingrediente.pollo: 2, Ingrediente.azucar: 1},
    {Comida.almuerzo, Comida.cena},
    fiestas: {Festividad.medioOtono},
    recetario: 'recetario_medio_otono',
  ),

  // ---- Con lo que se siembra desde el 15-12-2026 ----
  limonada(
    'limonada',
    'limonada',
    {Ingrediente.limon: 2, Ingrediente.azucar: 1},
    {Comida.desayuno},
  ),
  ensaladaPepino(
    'ensalada_pepino',
    'ensalada de pepino',
    {Ingrediente.pepino: 1, Ingrediente.tomate: 1, Ingrediente.cebolla: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  brocoliQueso(
    'brocoli_queso',
    'brócoli con queso',
    {Ingrediente.brocoli: 2, Ingrediente.queso: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  camoteHorno(
    'camote_horno',
    'camote al horno',
    {Ingrediente.camote: 2, Ingrediente.mantequilla: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  polloAji(
    'pollo_aji',
    'pollo al ají',
    {Ingrediente.aji: 1, Ingrediente.pollo: 1, Ingrediente.cebolla: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  frijolesArroz(
    'frijoles_arroz',
    'frijoles con arroz',
    {Ingrediente.frijol: 2, Ingrediente.arroz: 1},
    {Comida.almuerzo, Comida.cena},
  ),
  duraznosCrema(
    'duraznos_crema',
    'duraznos con crema',
    {Ingrediente.durazno: 2, Ingrediente.leche: 1, Ingrediente.azucar: 1},
    {Comida.desayuno},
    postre: true,
  ),
  galletasMani(
    'galletas_mani',
    'galletas de maní',
    {Ingrediente.mani: 2, Ingrediente.trigo: 1, Ingrediente.azucar: 1},
    {Comida.desayuno},
    postre: true,
  ),

  /// El pan desde cero: no va a la olla. Se amasa, la masa crece unas
  /// horas y después se hornea ([PanCasero]).
  panCasero(
    'pan_casero',
    'pan casero',
    {Ingrediente.trigo: 2, Ingrediente.sal: 1, Ingrediente.mantequilla: 1},
    {Comida.desayuno},
    horno: true,
  );

  const Receta(
    this.dibujo,
    this.nombre,
    this.ingredientes,
    this.comidas, {
    this.fiestas = const {},
    this.recetario,
    this.postre = false,
    this.horno = false,
  });

  /// Se hace aparte, en el horno ([PanCasero]): no sale en el menú.
  final bool horno;

  /// Va en "Postres" en el menú (se comen en el desayuno o de merienda).
  final bool postre;

  /// Id del recetario ([Especial.recetario]) que hay que comprar para
  /// cocinarla (null si viene con la cocina).
  final String? recetario;

  /// ¿Aparece en la cocina? (de temporada y, si es de un recetario, que lo
  /// hayan comprado).
  bool disponible(EstadoCasita estado, DateTime hoy) =>
      !horno &&
      deTemporada(hoy) &&
      (recetario == null || estado.tenemos.contains(recetario));

  /// Si es comida de fiesta: solo se cocina mientras dura alguna de estas.
  final Set<Festividad> fiestas;

  /// ¿Se puede cocinar [hoy]? (lo de fiesta, solo en su fecha).
  bool deTemporada(DateTime hoy) =>
      fiestas.isEmpty || fiestas.any((f) => f.activaEn(hoy) != null);

  final String dibujo;
  final String nombre;
  final Map<Ingrediente, int> ingredientes;

  /// En qué comidas se lo comen.
  final Set<Comida> comidas;

  /// Lo que pica el que ayuda.
  Ingrediente get principal => ingredientes.keys.first;

  /// "2 🍅", "1 🥬 + 1 🍅".
  String get cuesta =>
      [for (final e in ingredientes.entries) '${e.value} ${e.key.emoji}']
          .join(' + ');

  /// Cuánto rato se lo siguen comiendo después de cocinarlo.
  static const dura = Duration(hours: 24);

  /// Lo que hace la pareja para ayudar a que salga (según la receta).
  PasoCocina get paso => PasoCocina.de(this);
}

/// Cocinar juntos: uno pone la receta en la olla y el otro ayuda con un
/// paso que depende de la receta (amasar el pan, licuar el batido…).
enum PasoCocina {
  picar('Picar', 'picando', 'Toca la tabla para picar', veces: 6),
  amasar('Amasar', 'amasando', 'Toca la masa para amasarla', veces: 8),
  licuar(
    'Licuar',
    'licuando',
    'Mantén apretado el botón hasta que esté licuado',
    veces: 1,
  ),
  voltear(
    'Voltear',
    'volteando',
    'Toca cuando la flecha esté en la zona amarilla',
    veces: 2,
  ),
  revolver(
    'Revolver',
    'revolviendo',
    'Gira el dedo dentro de la olla para revolver',
    veces: 3,
  ),
  enrollar('Enrollar', 'enrollando', 'Toca cada uno para cerrarlo', veces: 4);

  const PasoCocina(
    this.boton,
    this.gerundio,
    this.instruccion, {
    required this.veces,
  });

  /// "Amasar": el botón y el título.
  final String boton;

  /// "amasando": "te ayude amasando".
  final String gerundio;

  /// Qué hacer en el minijuego.
  final String instruccion;

  /// Cuántas veces (toques, vueltas, volteos…) hasta que sale.
  final int veces;

  /// "amasar" (en minúscula).
  String get verbo => boton.toLowerCase();

  static const _amasar = {
    Receta.pizzaTomate,
    Receta.pizzaMargarita,
    Receta.pizzaCuatroQuesos,
    Receta.pizzaPepperoni,
    Receta.pizzaVegetariana,
    Receta.pizzaPollo,
    Receta.pizzaAjo,
    Receta.pizzaBerenjena,
    Receta.panAjo,
    Receta.panNavidad,
    Receta.rollosCanela,
    Receta.rollosCanelaGlaseado,
    Receta.rollosCanelaChocolate,
    Receta.rollosCanelaMiel,
    Receta.rollosCanelaCalabaza,
    Receta.rollosCanelaFresa,
    Receta.rollosCanelaArandano,
    Receta.galletas,
    Receta.galletasChocolate,
    Receta.galletasJengibre,
    Receta.galletasNavidad,
    Receta.pastelesLuna,
    Receta.pastelesLunaFresa,
    Receta.mochiFresa,
    Receta.nianGao,
    Receta.quiche,
    Receta.tartaFresa,
    Receta.pieCalabaza,
    Receta.panCasero,
    Receta.galletasMani,
  };

  static const _licuar = {
    Receta.limonada,
    Receta.batidoFresa,
    Receta.jugoSandia,
    Receta.smoothieArandanos,
    Receta.gazpacho,
    Receta.heladoSandia,
  };

  static const _voltear = {
    Receta.panquequesArandanos,
    Receta.crepasFresa,
    Receta.wafflesFresa,
    Receta.tortillaPapa,
    Receta.panFrances,
    Receta.omelette,
    Receta.hamburguesa,
  };

  static const _revolver = {
    Receta.sopaTomate,
    Receta.cremaCalabaza,
    Receta.sopaQuinua,
    Receta.guisoArvejas,
    Receta.sopaVerduras,
    Receta.minestrone,
    Receta.sopaCebolla,
    Receta.sopaPollo,
    Receta.sopaFideo,
    Receta.cremaVerduras,
    Receta.sopaMiso,
    Receta.cremaZanahoria,
    Receta.sopaAjo,
    Receta.risotto,
    Receta.congee,
    Receta.ramen,
    Receta.goulash,
    Receta.curryCalabaza,
    Receta.arrozLeche,
    Receta.ponche,
    Receta.purePapas,
    Receta.polloAji,
    Receta.frijolesArroz,
  };

  static const _enrollar = {
    Receta.dumplings,
    Receta.zongziSalado,
    Receta.zongziDulce,
    Receta.sushi,
    Receta.rollitosPrimavera,
    Receta.tangyuan,
    Receta.enchiladas,
  };

  static PasoCocina de(Receta r) {
    if (_amasar.contains(r)) return amasar;
    if (_licuar.contains(r)) return licuar;
    if (_voltear.contains(r)) return voltear;
    if (_revolver.contains(r)) return revolver;
    if (_enrollar.contains(r)) return enrollar;
    return picar;
  }
}

/// Los cuartos de la casita. La sala viene con la casita; los demás se
/// abren con pescaditos (se compran como una [Cosa] con [Cosa.cuarto]).
enum Cuarto {
  sala('Sala', 0),
  cocina('Cocina', 200, base: 'cuarto_cocina'),
  dormitorio('Dormitorio', 250, base: 'cuarto_dormitorio'),
  jardin('Jardín', 300, base: 'cuarto_jardin', marco: 'marco_jardin'),
  bano('Baño', 220, base: 'cuarto_bano'),
  juegos('Cuarto de juegos', 240, base: 'cuarto_juegos'),
  huerto('Huerto', 260, base: 'cuarto_huerto', marco: 'marco_jardin'),
  terraza('Terraza', 280, base: 'cuarto_terraza', marco: 'marco_terraza');

  const Cuarto(this.nombre, this.precio, {this.base, this.marco = 'marco'});

  final String nombre;
  final int precio;

  /// Capa con lo fijo del cuarto (mesón, ventanita, cerca), encima de la
  /// pared y el piso. La sala no tiene.
  final String? base;

  /// Capa del borde (techito o setos).
  final String marco;

  /// Id de la [Cosa] que abre este cuarto.
  String get idCompra => 'cuarto_$name';

  List<Lugar> get lugares =>
      Lugar.values.where((l) => l.cuarto == this).toList();
}

/// Lugares de cada cuarto, en el orden en que se dibujan (de atrás hacia
/// adelante). [zona] es dónde queda, en píxeles del dibujo, para recortar
/// la vista previa en la tienda y para saber qué se tocó en el cuarto.
enum Lugar {
  pared('Pared', ZonaCasita(2, 14, 76, 46), inicial: 'pared_crema', fijo: true),
  piso('Piso', ZonaCasita(2, 60, 76, 40), inicial: 'piso_madera', fijo: true),
  alfombra('Alfombra', ZonaCasita(12, 72, 56, 26)),
  ventana('Ventana', ZonaCasita(4, 16, 34, 34), inicial: 'ventana_simple'),
  pecera('Pecera', ZonaCasita(7, 34, 14, 12)),
  pajarito('Pajarito', ZonaCasita(24, 36, 10, 10)),
  cuadro('Cuadro', ZonaCasita(46, 16, 22, 20)),
  adorno('Adorno', ZonaCasita(2, 14, 76, 14)),
  lampara('Luces', ZonaCasita(63, 28, 15, 34)),
  sofa('Sofá', ZonaCasita(22, 40, 40, 24)),
  planta('Planta', ZonaCasita(2, 40, 16, 22)),
  camita('Camita', ZonaCasita(56, 76, 22, 20)),
  temporada('Festivo', ZonaCasita(1, 66, 26, 34)),

  // Cocina
  paredCocina(
    'Pared',
    ZonaCasita(2, 14, 76, 46),
    cuarto: Cuarto.cocina,
    inicial: 'pared_cocina_azulejos',
    fijo: true,
  ),
  pisoCocina(
    'Piso',
    ZonaCasita(2, 60, 76, 40),
    cuarto: Cuarto.cocina,
    inicial: 'piso_cocina_terracota',
    fijo: true,
  ),
  repisa('Repisa', ZonaCasita(43, 16, 33, 18), cuarto: Cuarto.cocina),
  refri('Refri', ZonaCasita(4, 18, 16, 46), cuarto: Cuarto.cocina),
  estufa('Estufa', ZonaCasita(19, 32, 18, 31), cuarto: Cuarto.cocina),
  mesa('Mesa', ZonaCasita(58, 50, 21, 30), cuarto: Cuarto.cocina),
  comida('Comida', ZonaCasita(59, 50, 15, 13), cuarto: Cuarto.cocina),
  comedero('Platito', ZonaCasita(3, 84, 21, 13), cuarto: Cuarto.cocina),

  // Dormitorio
  paredDorm(
    'Pared',
    ZonaCasita(2, 14, 76, 46),
    cuarto: Cuarto.dormitorio,
    inicial: 'pared_dorm_celeste',
    fijo: true,
  ),
  pisoDorm(
    'Piso',
    ZonaCasita(2, 60, 76, 40),
    cuarto: Cuarto.dormitorio,
    inicial: 'piso_dorm_madera',
    fijo: true,
  ),
  alfombraCama(
    'Alfombra',
    ZonaCasita(14, 76, 52, 22),
    cuarto: Cuarto.dormitorio,
  ),
  ropero('Ropero', ZonaCasita(3, 15, 22, 49), cuarto: Cuarto.dormitorio),
  cuadroCama('Cuadro', ZonaCasita(50, 16, 20, 17), cuarto: Cuarto.dormitorio),
  velador('Velador', ZonaCasita(29, 40, 15, 25), cuarto: Cuarto.dormitorio),
  cama('Cama', ZonaCasita(43, 36, 36, 34), cuarto: Cuarto.dormitorio),

  // Jardín
  cielo(
    'Cielo',
    ZonaCasita(2, 14, 76, 36),
    cuarto: Cuarto.jardin,
    inicial: 'cielo_dia',
    fijo: true,
  ),
  arbol('Árbol', ZonaCasita(46, 14, 33, 53), cuarto: Cuarto.jardin),
  farol('Farol', ZonaCasita(2, 24, 15, 40), cuarto: Cuarto.jardin),
  flores('Flores', ZonaCasita(2, 50, 20, 22), cuarto: Cuarto.jardin),
  asiento('Banca', ZonaCasita(22, 40, 28, 26), cuarto: Cuarto.jardin),
  estanque('Estanque', ZonaCasita(53, 66, 26, 30), cuarto: Cuarto.jardin),

  // Baño
  paredBano(
    'Pared',
    ZonaCasita(2, 14, 76, 46),
    cuarto: Cuarto.bano,
    inicial: 'pared_bano_menta',
    fijo: true,
  ),
  pisoBano(
    'Piso',
    ZonaCasita(2, 60, 76, 40),
    cuarto: Cuarto.bano,
    inicial: 'piso_bano_blanco',
    fijo: true,
  ),
  lavamanos('Lavamanos', ZonaCasita(3, 16, 18, 45), cuarto: Cuarto.bano),
  toallero('Toallas', ZonaCasita(23, 33, 20, 16), cuarto: Cuarto.bano),
  repisaBano('Repisa', ZonaCasita(49, 17, 29, 17), cuarto: Cuarto.bano),
  tina('Tina', ZonaCasita(42, 38, 37, 28), cuarto: Cuarto.bano),
  tapete('Tapete', ZonaCasita(17, 84, 46, 14), cuarto: Cuarto.bano),
  arenero('Arenero', ZonaCasita(2, 77, 19, 21), cuarto: Cuarto.bano),
  patito('Juguetes', ZonaCasita(62, 77, 17, 21), cuarto: Cuarto.bano),

  // Cuarto de juegos (en el ático)
  paredJuegos(
    'Pared',
    ZonaCasita(2, 14, 76, 46),
    cuarto: Cuarto.juegos,
    inicial: 'pared_juegos_nubes',
    fijo: true,
  ),
  pisoJuegos(
    'Piso',
    ZonaCasita(2, 60, 76, 40),
    cuarto: Cuarto.juegos,
    inicial: 'piso_juegos_goma',
    fijo: true,
  ),
  colgante('Colgante', ZonaCasita(12, 14, 22, 26), cuarto: Cuarto.juegos),
  estante('Estante', ZonaCasita(49, 17, 30, 18), cuarto: Cuarto.juegos),
  torre('Para trepar', ZonaCasita(2, 26, 21, 64), cuarto: Cuarto.juegos),
  pelotero('Rincón', ZonaCasita(56, 46, 23, 44), cuarto: Cuarto.juegos),
  juguetes('Juguetes', ZonaCasita(23, 85, 36, 14), cuarto: Cuarto.juegos),

  // Huerto
  fondoHuerto('Al fondo', ZonaCasita(24, 16, 34, 42), cuarto: Cuarto.huerto),
  tomatera('Plantas altas', ZonaCasita(2, 30, 21, 60), cuarto: Cuarto.huerto),
  bancal('Bancal', ZonaCasita(59, 66, 20, 30), cuarto: Cuarto.huerto),
  surco('Surco', ZonaCasita(21, 86, 38, 13), cuarto: Cuarto.huerto),

  // Terraza (arriba de la pérgola). El cielo cambia solo con la hora
  // (cielo_terraza_<hora>.png, ver EstadoCasita.capas).
  pisoTerraza(
    'Piso',
    ZonaCasita(2, 50, 76, 50),
    cuarto: Cuarto.terraza,
    inicial: 'piso_terraza_madera',
    fijo: true,
  ),
  lucesTerraza('Luces', ZonaCasita(2, 14, 76, 14), cuarto: Cuarto.terraza),
  plantasTerraza('Plantas', ZonaCasita(2, 14, 16, 40), cuarto: Cuarto.terraza),
  telescopio('Telescopio', ZonaCasita(56, 30, 22, 46), cuarto: Cuarto.terraza),
  cojines('Para sentarse', ZonaCasita(12, 84, 56, 15), cuarto: Cuarto.terraza);

  const Lugar(
    this.nombre,
    this.zona, {
    this.inicial,
    this.cuarto = Cuarto.sala,
    this.fijo = false,
  });

  final String nombre;
  final Cuarto cuarto;
  final ZonaCasita zona;

  /// Lo que hay al principio (gratis). Pared y piso siempre tienen algo.
  final String? inicial;

  /// Pared, piso y cielo: siempre tienen algo (no se pueden quitar).
  final bool fijo;

  bool get siempreLleno => fijo;

  static Lugar? deId(String id) {
    for (final l in values) {
      if (l.name == id) return l;
    }
    return null;
  }
}

/// Partes del gatito donde va la ropita (una prenda por parte).
/// En el orden en que se dibujan (lo de la cabeza va encima de todo).
enum Parte {
  cuerpo('Ropa'),
  cuello('Cuello'),
  cara('Cara'),
  cabeza('Cabeza');

  const Parte(this.nombre);
  final String nombre;
}

/// Un rectángulo en píxeles del dibujo.
class ZonaCasita {
  const ZonaCasita(this.x, this.y, this.w, this.h);
  final double x, y, w, h;

  bool contiene(double px, double py) =>
      px >= x && px < x + w && py >= y && py < y + h;
}

/// Cosas de la tienda que no van en la casita sino en el resto de la app.
enum Especial {
  /// Un tema de colores para toda la app (`tema_<clave>`, ver [TemaApp]).
  tema,

  /// Un paquete de stickers para las notas (ver [Catalogo.stickersDe]).
  stickers,

  /// Un gatito bebé adoptado (`bebe_<color>`): pasea por los cuartos.
  bebe,

  /// Un recetario: abre recetas nuevas en la cocina (ver [Receta.recetario]).
  recetario,
}

/// Algo de la tienda: un mueble (con [lugar]), ropita (con [parte]), un
/// cuarto o algo especial para la app ([especial]).
class Cosa {
  const Cosa(
    this.id,
    this.nombre,
    this.precio, {
    this.lugar,
    this.parte,
    this.zonaPropia,
    this.cuarto,
    this.fiesta,
    this.otraFiesta,
    this.deEpoca = false,
    this.especial,
    this.semilla = false,
    this.deDos = false,
  }) : assert(
         (lugar != null ? 1 : 0) +
                 (parte != null ? 1 : 0) +
                 (cuarto != null ? 1 : 0) +
                 (especial != null ? 1 : 0) ==
             1,
       );

  /// Tema de colores o paquete de stickers.
  final Especial? especial;

  final String id;
  final String nombre;

  /// En pescaditos. 0 = viene con la casita.
  final int precio;
  final Lugar? lugar;
  final Parte? parte;

  /// Si es un cuarto nuevo para la casita.
  final Cuarto? cuarto;

  /// Si es de temporada: solo se compra mientras dura esta festividad.
  final Festividad? fiesta;

  /// Otra festividad en la que también se vende (el pavo: Acción de
  /// Gracias y Navidad).
  final Festividad? otraFiesta;

  /// "Navidad" o "Navidad y Acción de Gracias".
  String get fiestasTexto =>
      [fiesta?.nombre, otraFiesta?.nombre].nonNulls.join(' y ');

  /// Ropa de época o de otras culturas (va en su propia vitrina).
  final bool deEpoca;

  /// Semillas: se siembran y crecen en unos días (ver
  /// [EstadoCasita.etapa]).
  final bool semilla;

  /// Conjunto de pareja: se compra una vez y se lo ponen los dos gatitos
  /// (no tiene dueño).
  final bool deDos;

  /// ¿Se puede comprar [hoy]? (lo de temporada, solo en su fecha).
  bool aLaVenta(DateTime hoy, {DateTime? inicioPareja}) =>
      fiesta == null ||
      fiesta!.activaEn(hoy, inicioPareja: inicioPareja) != null ||
      otraFiesta?.activaEn(hoy, inicioPareja: inicioPareja) != null;

  /// Dónde queda en el dibujo, si no es la zona de siempre de su lugar.
  final ZonaCasita? zonaPropia;

  ZonaCasita get zona =>
      zonaPropia ?? lugar?.zona ?? const ZonaCasita(0, 0, 80, 104);

  bool get esRopa => parte != null;
  bool get esComida => lugar == Lugar.comida;
  bool get esCuarto => cuarto != null;
  bool get esEspecial => especial != null;

  bool get esBebe => especial == Especial.bebe;

  /// Color del gatito bebé (`bebe_calico` → `calico`).
  String get colorBebe => id.substring('bebe_'.length);

  /// Clave del tema (`tema_sakura` → `sakura`).
  String get claveTema => id.substring('tema_'.length);
  bool get gratis => precio == 0;

  /// PNG del mueble. La ropita tiene uno por gatito ([assetRopa]).
  String get asset => Casita.asset(id);

  /// La comida delante de los gatitos, cuando tú les das de comer
  /// (`delante_<comida>.png`, ver `generar_acciones.py`).
  String get assetDelante =>
      Casita.asset('delante_${id.substring('comida_'.length)}');
  String assetRopa(String gatito) => Casita.asset('ropa_${id}_$gatito');

  /// Accesorio chiquito para los gatitos bebés (no para los grandes).
  bool get paraBebe => id.startsWith('mini_');

  /// El accesorio del bebé en un cuadro de su paseo ('a', 'b' o 'zz').
  String assetBebe(String cuadro) => Casita.asset('ropa_${id}_$cuadro');
}

/// Todo lo que se puede tener en la casita.
class Catalogo {
  Catalogo._();

  static const cosas = <Cosa>[
    // Paredes
    Cosa('pared_crema', 'Pared crema', 0, lugar: Lugar.pared),
    Cosa('pared_rosa', 'Pared rosa con lunares', 60, lugar: Lugar.pared),
    Cosa('pared_menta', 'Pared menta', 60, lugar: Lugar.pared),
    Cosa(
      'pared_estrellas',
      'Pared de noche estrellada',
      80,
      lugar: Lugar.pared,
    ),
    // Pisos
    Cosa('piso_madera', 'Piso de madera', 0, lugar: Lugar.piso),
    Cosa('piso_cuadros', 'Piso de cuadritos', 60, lugar: Lugar.piso),
    Cosa('piso_azul', 'Piso azul marino', 60, lugar: Lugar.piso),
    // Ventanas
    Cosa('ventana_simple', 'Ventana', 0, lugar: Lugar.ventana),
    Cosa('ventana_cortinas', 'Ventana con cortinas', 50, lugar: Lugar.ventana),
    Cosa('ventana_luna', 'Ventana con luna', 90, lugar: Lugar.ventana),
    // Cuadros
    Cosa('cuadro_pescadito', 'Cuadro de pescadito', 30, lugar: Lugar.cuadro),
    Cosa('cuadro_corazon', 'Cuadro de corazón', 30, lugar: Lugar.cuadro),
    Cosa('cuadro_foto', 'Foto de los dos', 60, lugar: Lugar.cuadro),
    Cosa('cuadro_koi', 'Cuadro de kois', 40, lugar: Lugar.cuadro),
    // Visitantes (en la repisa de la ventana)
    Cosa('pajarito_azul', 'Pajarito azul', 100, lugar: Lugar.pajarito),
    Cosa('pajarito_canario', 'Canario', 100, lugar: Lugar.pajarito),
    Cosa('pajarito_rosa', 'Pajarito rosado', 120, lugar: Lugar.pajarito),
    Cosa('pecera_pececito', 'Pecera con pececito', 120, lugar: Lugar.pecera),
    Cosa('pecera_pareja', 'Pecera de dos peces', 180, lugar: Lugar.pecera),
    Cosa('pecera_koi', 'Pecera con kois', 150, lugar: Lugar.pecera),
    // Luces
    Cosa('lampara_pie', 'Lámpara de pie', 50, lugar: Lugar.lampara),
    Cosa(
      'lampara_guirnalda',
      'Guirnalda de luces',
      70,
      lugar: Lugar.lampara,
      zonaPropia: ZonaCasita(2, 14, 76, 12),
    ),
    Cosa(
      'lampara_luna',
      'Lámpara de luna',
      80,
      lugar: Lugar.lampara,
      zonaPropia: ZonaCasita(33, 14, 16, 26),
    ),
    // Sofás
    Cosa('sofa_azul', 'Sofá azul', 120, lugar: Lugar.sofa),
    Cosa('sofa_rosa', 'Sofá rosa', 120, lugar: Lugar.sofa),
    // Plantas
    Cosa('planta_cactus', 'Cactus', 30, lugar: Lugar.planta),
    Cosa('planta_monstera', 'Monstera', 40, lugar: Lugar.planta),
    // Alfombras
    Cosa('alfombra_redonda', 'Alfombra redonda', 50, lugar: Lugar.alfombra),
    Cosa('alfombra_rayas', 'Alfombra a rayas', 50, lugar: Lugar.alfombra),
    Cosa('alfombra_corazon', 'Alfombra corazón', 80, lugar: Lugar.alfombra),
    // Camitas
    Cosa('camita_carton', 'Caja de cartón', 40, lugar: Lugar.camita),
    Cosa('camita_cojin', 'Camita cojín', 60, lugar: Lugar.camita),
    // Ropita (sirve para los dos gatitos)
    Cosa('mono', 'Corbatín', 40, parte: Parte.cuello),
    Cosa('bufanda', 'Bufanda', 50, parte: Parte.cuello),
    Cosa('lentes', 'Lentes', 60, parte: Parte.cara),
    Cosa('gorrito', 'Gorrito de lana', 70, parte: Parte.cabeza),
    Cosa('corona', 'Coronita', 150, parte: Parte.cabeza),
    Cosa('bandana', 'Pañuelo', 40, parte: Parte.cuello),
    Cosa('gorra', 'Gorra', 60, parte: Parte.cabeza),
    Cosa('lentes_sol', 'Lentes de sol', 80, parte: Parte.cara),
    Cosa('copa', 'Sombrero de copa', 120, parte: Parte.cabeza),
    // Gorritos que van con las pijamas, boinas y sombreros
    Cosa('gorro_murcielago', 'Gorro de murcielaguito', 50, parte: Parte.cabeza),
    Cosa('gorro_dino', 'Gorro de dinosaurio', 50, parte: Parte.cabeza),
    Cosa(
      'gorro_monstruo',
      'Gorro de monstruo gigante',
      50,
      parte: Parte.cabeza,
    ),
    Cosa('gorro_ovejita', 'Gorro de ovejita', 50, parte: Parte.cabeza),
    Cosa('boina_roja', 'Boina roja', 50, parte: Parte.cabeza),
    Cosa('boina_negra', 'Boina negra', 50, parte: Parte.cabeza),
    Cosa('boina_camel', 'Boina camel', 50, parte: Parte.cabeza),
    Cosa('gorro_pescador', 'Gorro de pescador', 45, parte: Parte.cabeza),
    Cosa('sombrero_paja', 'Sombrero de paja', 50, parte: Parte.cabeza),
    Cosa('gorro_marinero', 'Gorro de marinero', 45, parte: Parte.cabeza),
    Cosa('gorro_chef', 'Gorro de chef', 50, parte: Parte.cabeza),
    Cosa('sombrero_vaquero', 'Sombrero vaquero', 60, parte: Parte.cabeza),
    Cosa('gorro_rana', 'Gorro de ranita', 50, parte: Parte.cabeza),
    Cosa('gorro_pompon', 'Gorrito con pompón', 45, parte: Parte.cabeza),
    Cosa('baberito', 'Baberito para comer', 30, parte: Parte.cuello),
    // Ropa de pareja y accesorios
    Cosa('sueter_corazon', 'Suéter con corazón', 120, parte: Parte.cuerpo),
    Cosa('pijama_sol', 'Pijama de sol', 110, parte: Parte.cuerpo),
    Cosa('pijama_luna', 'Pijama de luna', 110, parte: Parte.cuerpo),
    Cosa('poleron_pareja', 'Polerón de pareja', 100, parte: Parte.cuerpo),
    Cosa(
      'sueter_navidad',
      'Suéter navideño',
      120,
      parte: Parte.cuerpo,
      fiesta: Festividad.navidad,
    ),
    Cosa('alitas', 'Alitas de ángel', 250, parte: Parte.cuello),
    Cosa('mochilita', 'Mochilita', 150, parte: Parte.cuello),
    Cosa('collar_placa', 'Collar con placa', 90, parte: Parte.cuello),
    Cosa('lacito', 'Lacito', 50, parte: Parte.cabeza),
    Cosa('corona_oro', 'Corona de oro', 1500, parte: Parte.cabeza),

    // Cuartos nuevos
    Cosa('cuarto_cocina', 'Cocina', 200, cuarto: Cuarto.cocina),
    Cosa('cuarto_dormitorio', 'Dormitorio', 250, cuarto: Cuarto.dormitorio),
    Cosa('cuarto_jardin', 'Jardín', 300, cuarto: Cuarto.jardin),
    Cosa('cuarto_bano', 'Baño', 220, cuarto: Cuarto.bano),
    Cosa('cuarto_juegos', 'Cuarto de juegos', 240, cuarto: Cuarto.juegos),
    Cosa('cuarto_huerto', 'Huerto', 260, cuarto: Cuarto.huerto),
    Cosa('cuarto_terraza', 'Terraza', 280, cuarto: Cuarto.terraza),

    // Cocina
    Cosa('repisa_frascos', 'Repisa con frascos', 40, lugar: Lugar.repisa),
    Cosa('repisa_tazas', 'Repisa con tazas', 40, lugar: Lugar.repisa),
    Cosa('refri_crema', 'Refri crema', 90, lugar: Lugar.refri),
    Cosa('refri_azul', 'Refri azul', 90, lugar: Lugar.refri),
    Cosa('estufa_blanca', 'Estufa blanca', 80, lugar: Lugar.estufa),
    Cosa('horno_retro', 'Estufa retro', 100, lugar: Lugar.estufa),
    Cosa('mesa_cuadros', 'Mesa de picnic', 70, lugar: Lugar.mesa),
    Cosa('mesa_azul', 'Mesa celeste', 60, lugar: Lugar.mesa),
    Cosa('comedero_simple', 'Platito', 30, lugar: Lugar.comedero),
    Cosa('comedero_doble', 'Platitos para dos', 50, lugar: Lugar.comedero),

    // Dormitorio
    Cosa('alfombra_nube', 'Alfombra nube', 50, lugar: Lugar.alfombraCama),
    Cosa('alfombra_luna', 'Alfombra de luna', 60, lugar: Lugar.alfombraCama),
    Cosa('ropero_madera', 'Ropero de madera', 90, lugar: Lugar.ropero),
    Cosa('ropero_blanco', 'Ropero blanco', 90, lugar: Lugar.ropero),
    Cosa('cuadro_constelacion', 'Constelación', 30, lugar: Lugar.cuadroCama),
    Cosa('cuadro_amor', 'Dos corazones', 30, lugar: Lugar.cuadroCama),
    Cosa('velador_lampara', 'Velador con lámpara', 50, lugar: Lugar.velador),
    Cosa('velador_flores', 'Velador con flores', 50, lugar: Lugar.velador),
    Cosa('cama_estrellas', 'Cama de estrellas', 150, lugar: Lugar.cama),
    Cosa('cama_corazones', 'Cama de corazones', 150, lugar: Lugar.cama),

    // Jardín
    Cosa('arbol_manzano', 'Manzano', 120, lugar: Lugar.arbol),
    Cosa('arbol_cerezo', 'Cerezo en flor', 140, lugar: Lugar.arbol),
    Cosa('farol', 'Farol', 50, lugar: Lugar.farol),
    Cosa('casita_pajaros', 'Casita de pájaros', 60, lugar: Lugar.farol),
    Cosa(
      'flores_tulipanes',
      'Semillas de tulipán',
      25,
      lugar: Lugar.flores,
      semilla: true,
    ),
    Cosa(
      'flores_girasoles',
      'Semillas de girasol',
      25,
      lugar: Lugar.flores,
      semilla: true,
    ),
    Cosa(
      'flores_margaritas',
      'Semillas de margarita',
      20,
      lugar: Lugar.flores,
      semilla: true,
    ),
    Cosa(
      'flores_rosas',
      'Semillas de rosa',
      30,
      lugar: Lugar.flores,
      semilla: true,
    ),
    Cosa(
      'flores_lavanda',
      'Semillas de lavanda',
      25,
      lugar: Lugar.flores,
      semilla: true,
    ),
    Cosa('banca_madera', 'Banca', 70, lugar: Lugar.asiento),
    Cosa('columpio', 'Columpio', 100, lugar: Lugar.asiento),
    Cosa('estanque_peces', 'Estanque con peces', 90, lugar: Lugar.estanque),
    Cosa('estanque_fuente', 'Fuente', 110, lugar: Lugar.estanque),
    // Kois: uno naranja y uno blanquito, como ellos.
    Cosa('estanque_koi', 'Estanque de kois', 140, lugar: Lugar.estanque),
    Cosa(
      'estanque_koi_loto',
      'Kois con flores de loto',
      170,
      lugar: Lugar.estanque,
    ),

    // Baño
    Cosa('pared_bano_menta', 'Azulejos menta', 0, lugar: Lugar.paredBano),
    Cosa('pared_bano_rosa', 'Azulejos rosados', 50, lugar: Lugar.paredBano),
    Cosa('pared_bano_lila', 'Azulejos lila', 50, lugar: Lugar.paredBano),
    Cosa('piso_bano_blanco', 'Baldosas blancas', 0, lugar: Lugar.pisoBano),
    Cosa('piso_bano_celeste', 'Baldosas celestes', 50, lugar: Lugar.pisoBano),
    Cosa('tina_blanca', 'Tina con patitas', 120, lugar: Lugar.tina),
    Cosa('tina_rosa', 'Tina rosada', 130, lugar: Lugar.tina),
    Cosa('lavamanos_redondo', 'Lavamanos y espejo', 80, lugar: Lugar.lavamanos),
    Cosa(
      'lavamanos_corazon',
      'Lavamanos y espejo corazón',
      90,
      lugar: Lugar.lavamanos,
    ),
    Cosa('toallas_rayas', 'Toallas a rayas', 30, lugar: Lugar.toallero),
    Cosa('toallas_gatitos', 'Toallas de gatitos', 35, lugar: Lugar.toallero),
    Cosa(
      'repisa_bano_cepillos',
      'Champú y cepillos',
      40,
      lugar: Lugar.repisaBano,
    ),
    Cosa(
      'repisa_bano_velas',
      'Velitas y plantita',
      40,
      lugar: Lugar.repisaBano,
    ),
    Cosa('arenero_azul', 'Arenero', 40, lugar: Lugar.arenero),
    Cosa('arenero_casita', 'Arenero casita', 60, lugar: Lugar.arenero),
    Cosa('tapete_celeste', 'Tapete esponjoso', 40, lugar: Lugar.tapete),
    Cosa('tapete_huellitas', 'Tapete de huellitas', 45, lugar: Lugar.tapete),
    Cosa('patito_hule', 'Patito de hule', 25, lugar: Lugar.patito),
    Cosa('balde_juguetes', 'Balde con barquito', 35, lugar: Lugar.patito),

    // Cuarto de juegos
    Cosa('pared_juegos_nubes', 'Pared de nubes', 0, lugar: Lugar.paredJuegos),
    Cosa(
      'pared_juegos_arcoiris',
      'Pared arcoíris',
      50,
      lugar: Lugar.paredJuegos,
    ),
    Cosa(
      'pared_juegos_estrellas',
      'Pared de estrellas',
      50,
      lugar: Lugar.paredJuegos,
    ),
    Cosa(
      'piso_juegos_goma',
      'Piso de rompecabezas',
      0,
      lugar: Lugar.pisoJuegos,
    ),
    Cosa(
      'piso_juegos_madera',
      'Piso de madera clara',
      40,
      lugar: Lugar.pisoJuegos,
    ),
    Cosa('movil_estrellas', 'Móvil de estrellas', 40, lugar: Lugar.colgante),
    Cosa('globo_aerostatico', 'Lámpara de globo', 70, lugar: Lugar.colgante),
    Cosa('estante_peluches', 'Estante con peluches', 50, lugar: Lugar.estante),
    Cosa('estante_bloques', 'Bloques ABC', 40, lugar: Lugar.estante),
    Cosa('rascador_torre', 'Torre rascador', 100, lugar: Lugar.torre),
    Cosa('tobogan', 'Tobogán', 110, lugar: Lugar.torre),
    Cosa('piscina_pelotas', 'Piscina de pelotas', 120, lugar: Lugar.pelotero),
    Cosa('tipi', 'Carpita tipi', 90, lugar: Lugar.pelotero),
    Cosa('ratoncitos', 'Ratoncitos de juguete', 25, lugar: Lugar.juguetes),
    Cosa('cubos', 'Cubitos de colores', 25, lugar: Lugar.juguetes),

    // ---- Más cosas para la casa (17-12-2026) ----
    Cosa('estufa_amarilla', 'Cocina amarilla', 110, lugar: Lugar.estufa),
    Cosa('pared_cocina_azul', 'Azulejos azules', 70, lugar: Lugar.paredCocina),
    Cosa('mesa_celeste', 'Mesa con mantel celeste', 90, lugar: Lugar.mesa),
    Cosa('repisa_teteras', 'Repisa con teteras', 50, lugar: Lugar.repisa),
    Cosa(
      'comedero_pescadito',
      'Platito de pescadito',
      35,
      lugar: Lugar.comedero,
    ),
    Cosa('lampara_estrella', 'Lámpara de estrella', 80, lugar: Lugar.lampara),
    Cosa(
      'cuadro_gatito_luna',
      'Cuadro del gatito y la luna',
      70,
      lugar: Lugar.cuadro,
    ),
    Cosa('planta_limonero', 'Limonero en maceta', 70, lugar: Lugar.planta),
    Cosa(
      'alfombra_estrella_cama',
      'Alfombra de estrella',
      60,
      lugar: Lugar.alfombraCama,
    ),
    Cosa('velador_libros', 'Velador con libros', 50, lugar: Lugar.velador),
    Cosa(
      'lavamanos_estrella',
      'Espejo de estrella',
      80,
      lugar: Lugar.lavamanos,
    ),
    Cosa(
      'repisa_bano_patitos',
      'Repisa con patitos',
      40,
      lugar: Lugar.repisaBano,
    ),
    Cosa('arenero_menta', 'Arenero menta', 40, lugar: Lugar.arenero),
    Cosa('frasco_luciernagas', 'Frasco de luciérnagas', 60, lugar: Lugar.farol),
    Cosa(
      'colgante_nubes',
      'Móvil de nubes y estrellas',
      50,
      lugar: Lugar.colgante,
    ),
    Cosa('juguetes_tren', 'Trencito de madera', 40, lugar: Lugar.juguetes),

    // Huerto
    Cosa(
      'espantapajaros',
      'Espantapájaros gatito',
      80,
      lugar: Lugar.fondoHuerto,
    ),
    Cosa(
      'girasoles',
      'Semillas de girasoles gigantes',
      35,
      lugar: Lugar.fondoHuerto,
      semilla: true,
    ),
    Cosa(
      'tomatera',
      'Semillas de tomate',
      30,
      lugar: Lugar.tomatera,
      semilla: true,
    ),
    Cosa('maiz', 'Semillas de maíz', 30, lugar: Lugar.tomatera, semilla: true),
    Cosa(
      'zanahorias',
      'Semillas de zanahoria',
      25,
      lugar: Lugar.bancal,
      semilla: true,
    ),
    Cosa('fresas', 'Semillas de fresa', 30, lugar: Lugar.bancal, semilla: true),
    Cosa(
      'lechugas',
      'Semillas de lechuga',
      20,
      lugar: Lugar.surco,
      semilla: true,
    ),
    Cosa(
      'calabazas',
      'Semillas de calabaza',
      25,
      lugar: Lugar.surco,
      semilla: true,
    ),
    Cosa(
      'arvejas',
      'Semillas de arveja',
      25,
      lugar: Lugar.tomatera,
      semilla: true,
    ),
    Cosa('papas', 'Semillas de papa', 25, lugar: Lugar.bancal, semilla: true),
    Cosa(
      'cebollas',
      'Semillas de cebolla',
      20,
      lugar: Lugar.surco,
      semilla: true,
    ),
    Cosa(
      'sandias',
      'Semillas de sandía',
      30,
      lugar: Lugar.surco,
      semilla: true,
    ),
    Cosa('quinua', 'Semillas de quinua', 25, lugar: Lugar.surco, semilla: true),
    Cosa(
      'arandanos',
      'Semillas de arándano',
      35,
      lugar: Lugar.fondoHuerto,
      semilla: true,
    ),
    Cosa('trigo', 'Semillas de trigo', 25, lugar: Lugar.surco, semilla: true),
    Cosa(
      'albahaca',
      'Semillas de albahaca',
      20,
      lugar: Lugar.bancal,
      semilla: true,
    ),
    Cosa(
      'pimientos',
      'Semillas de pimiento',
      25,
      lugar: Lugar.tomatera,
      semilla: true,
    ),
    Cosa('arroz', 'Semillas de arroz', 25, lugar: Lugar.surco, semilla: true),
    Cosa(
      'ajos',
      'Dientes de ajo para sembrar',
      20,
      lugar: Lugar.surco,
      semilla: true,
    ),
    Cosa(
      'paltos',
      'Semilla de aguacate (palta)',
      40,
      lugar: Lugar.fondoHuerto,
      semilla: true,
    ),
    Cosa(
      'berenjenas',
      'Semillas de berenjena',
      25,
      lugar: Lugar.tomatera,
      semilla: true,
    ),

    // ---- Más semillas (15-12-2026) ----
    Cosa(
      'pepinos',
      'Semillas de pepino',
      25,
      lugar: Lugar.tomatera,
      semilla: true,
    ),
    Cosa('ajies', 'Semillas de ají', 25, lugar: Lugar.tomatera, semilla: true),
    Cosa(
      'frijoles',
      'Semillas de frijol',
      20,
      lugar: Lugar.tomatera,
      semilla: true,
    ),
    Cosa(
      'brocolis',
      'Semillas de brócoli',
      25,
      lugar: Lugar.bancal,
      semilla: true,
    ),
    Cosa(
      'camotes',
      'Esquejes de camote',
      25,
      lugar: Lugar.bancal,
      semilla: true,
    ),
    Cosa('mani', 'Semillas de maní', 20, lugar: Lugar.surco, semilla: true),
    Cosa(
      'limonero',
      'Arbolito de limón',
      40,
      lugar: Lugar.fondoHuerto,
      semilla: true,
    ),
    Cosa(
      'duraznero',
      'Arbolito de durazno',
      40,
      lugar: Lugar.fondoHuerto,
      semilla: true,
    ),

    // ---- Terraza (generar_terraza.py) ----
    Cosa('piso_terraza_madera', 'Piso de madera', 0, lugar: Lugar.pisoTerraza),
    Cosa(
      'piso_terraza_ladrillo',
      'Piso de ladrillo',
      50,
      lugar: Lugar.pisoTerraza,
    ),
    Cosa('telescopio', 'Telescopio', 150, lugar: Lugar.telescopio),
    Cosa(
      'telescopio_dorado',
      'Telescopio dorado',
      300,
      lugar: Lugar.telescopio,
    ),
    Cosa('cojines_terraza', 'Cojines', 70, lugar: Lugar.cojines),
    Cosa('puf_estrellas', 'Pufs de estrellas', 90, lugar: Lugar.cojines),
    Cosa('manta_picnic', 'Mantita de picnic', 60, lugar: Lugar.cojines),
    Cosa(
      'guirnalda_terraza',
      'Guirnalda de luces',
      60,
      lugar: Lugar.lucesTerraza,
    ),
    Cosa(
      'farolitos_papel',
      'Farolitos de papel',
      70,
      lugar: Lugar.lucesTerraza,
    ),
    Cosa('macetas_terraza', 'Macetitas', 50, lugar: Lugar.plantasTerraza),
    Cosa(
      'enredadera_flores',
      'Enredadera con flores',
      60,
      lugar: Lugar.plantasTerraza,
    ),

    // ---- Más para la sala ----
    Cosa('pared_lavanda', 'Pared lavanda', 60, lugar: Lugar.pared),
    Cosa('pared_durazno', 'Pared durazno', 60, lugar: Lugar.pared),
    Cosa('sofa_verde', 'Sofá verde', 120, lugar: Lugar.sofa),
    Cosa('sofa_mostaza', 'Sofá mostaza', 120, lugar: Lugar.sofa),
    Cosa('planta_suculentas', 'Suculentas', 35, lugar: Lugar.planta),
    Cosa('alfombra_gatito', 'Alfombra gatito', 70, lugar: Lugar.alfombra),
    Cosa(
      'lampara_papel',
      'Lámpara de papel',
      60,
      lugar: Lugar.lampara,
      zonaPropia: ZonaCasita(33, 14, 15, 18),
    ),

    // ---- Más para la cocina ----
    Cosa(
      'pared_cocina_azulejos',
      'Azulejos celestes',
      0,
      lugar: Lugar.paredCocina,
    ),
    Cosa('pared_cocina_rosa', 'Azulejos rosados', 50, lugar: Lugar.paredCocina),
    Cosa('pared_cocina_menta', 'Azulejos menta', 50, lugar: Lugar.paredCocina),
    Cosa(
      'pared_cocina_amarilla',
      'Azulejos amarillos',
      50,
      lugar: Lugar.paredCocina,
    ),
    Cosa(
      'piso_cocina_terracota',
      'Baldosas terracota',
      0,
      lugar: Lugar.pisoCocina,
    ),
    Cosa('piso_cocina_ajedrez', 'Piso de ajedrez', 60, lugar: Lugar.pisoCocina),
    Cosa('piso_cocina_madera', 'Piso de madera', 50, lugar: Lugar.pisoCocina),
    Cosa('refri_rosa', 'Refri rosa', 90, lugar: Lugar.refri),
    Cosa('refri_menta', 'Refri menta', 90, lugar: Lugar.refri),
    Cosa('refri_rojo', 'Refri rojo retro', 110, lugar: Lugar.refri),
    Cosa('comida_hamburguesa', 'Hamburguesa', 25, lugar: Lugar.comida),
    Cosa('comida_pizza', 'Pizza', 25, lugar: Lugar.comida),
    Cosa('comida_pollo_agridulce', 'Pollo agridulce', 30, lugar: Lugar.comida),
    Cosa('comida_empanadas', 'Empanadas', 25, lugar: Lugar.comida),
    Cosa('comida_sushi', 'Sushi', 30, lugar: Lugar.comida),
    Cosa('comida_ramen', 'Ramen', 30, lugar: Lugar.comida),
    Cosa('comida_tacos', 'Tacos', 25, lugar: Lugar.comida),
    Cosa('comida_papas_fritas', 'Papas fritas', 20, lugar: Lugar.comida),
    Cosa('comida_pastel', 'Pastel de fresa', 25, lugar: Lugar.comida),
    Cosa('comida_helado', 'Copa de helado', 20, lugar: Lugar.comida),
    Cosa(
      'comida_pastel_chocolate',
      'Pastel de chocolate',
      25,
      lugar: Lugar.comida,
    ),
    Cosa('comida_gaseosa_cola', 'Gaseosa de cola', 15, lugar: Lugar.comida),
    Cosa('comida_dumplings', 'Dumplings', 25, lugar: Lugar.comida),
    Cosa('comida_anticuchos', 'Anticuchos', 25, lugar: Lugar.comida),
    Cosa('comida_donas', 'Donas', 20, lugar: Lugar.comida),
    Cosa('comida_te_burbujas', 'Té de burbujas', 20, lugar: Lugar.comida),
    Cosa('comida_bao', 'Bao al vapor', 20, lugar: Lugar.comida),
    Cosa('comida_sopa_mani', 'Sopa de maní', 25, lugar: Lugar.comida),
    Cosa('comida_hot_dog', 'Hot dog', 20, lugar: Lugar.comida),
    Cosa('comida_onigiri', 'Onigiri', 20, lugar: Lugar.comida),
    Cosa('comida_churros', 'Churros con chocolate', 20, lugar: Lugar.comida),
    Cosa('comida_waffles', 'Waffles con fresa', 20, lugar: Lugar.comida),
    Cosa(
      'comida_galletas_gatito',
      'Galletas de gatito',
      15,
      lugar: Lugar.comida,
    ),
    Cosa('comida_malteada_fresa', 'Malteada de fresa', 20, lugar: Lugar.comida),
    Cosa('comida_tteokbokki', 'Tteokbokki', 25, lugar: Lugar.comida),

    // ---- Más para el dormitorio ----
    Cosa('pared_dorm_celeste', 'Pared celeste', 0, lugar: Lugar.paredDorm),
    Cosa('pared_dorm_lila', 'Pared lila', 50, lugar: Lugar.paredDorm),
    Cosa('pared_dorm_crema', 'Pared crema', 50, lugar: Lugar.paredDorm),
    Cosa('pared_dorm_noche', 'Pared de noche', 70, lugar: Lugar.paredDorm),
    Cosa('piso_dorm_madera', 'Piso de madera', 0, lugar: Lugar.pisoDorm),
    Cosa('piso_dorm_moqueta', 'Alfombrado gris', 60, lugar: Lugar.pisoDorm),
    Cosa('piso_dorm_rosa', 'Alfombrado rosa', 60, lugar: Lugar.pisoDorm),

    // ---- Más para el jardín ----
    Cosa('cielo_dia', 'Cielo de día', 0, lugar: Lugar.cielo),
    Cosa('cielo_atardecer', 'Atardecer', 80, lugar: Lugar.cielo),
    Cosa('cielo_noche', 'Noche estrellada', 80, lugar: Lugar.cielo),

    // ---- Tienda grande (26-11-2026): para tener qué comprar un buen rato ----
    // Sala
    Cosa('pared_cielo', 'Pared celeste cielo', 70, lugar: Lugar.pared),
    Cosa('pared_vainilla', 'Pared vainilla', 70, lugar: Lugar.pared),
    Cosa('pared_corazones', 'Pared de corazoncitos', 90, lugar: Lugar.pared),
    Cosa('pared_noche', 'Pared de noche estrellada', 110, lugar: Lugar.pared),
    Cosa('piso_parquet', 'Piso de parquet', 90, lugar: Lugar.piso),
    Cosa('piso_gris', 'Piso gris', 80, lugar: Lugar.piso),
    Cosa('sofa_lila', 'Sofá lila', 160, lugar: Lugar.sofa),
    Cosa('sofa_menta', 'Sofá menta', 160, lugar: Lugar.sofa),
    Cosa('sofa_terracota', 'Sofá terracota', 170, lugar: Lugar.sofa),
    Cosa('sofa_cielo', 'Sofá celeste', 160, lugar: Lugar.sofa),
    Cosa('sofa_negro', 'Sofá negro', 200, lugar: Lugar.sofa),
    Cosa('sofa_crema', 'Sofá crema', 180, lugar: Lugar.sofa),
    Cosa('planta_helecho', 'Helecho', 70, lugar: Lugar.planta),
    Cosa('planta_bonsai', 'Bonsái', 150, lugar: Lugar.planta),
    Cosa('planta_girasol', 'Girasoles en maceta', 80, lugar: Lugar.planta),
    // Cocina
    Cosa('refri_lila', 'Refri lila', 140, lugar: Lugar.refri),
    Cosa('refri_amarillo', 'Refri amarillo', 140, lugar: Lugar.refri),
    Cosa('refri_negro', 'Refri negro', 180, lugar: Lugar.refri),
    Cosa('refri_durazno', 'Refri durazno', 140, lugar: Lugar.refri),
    Cosa('refri_celeste', 'Refri celeste', 140, lugar: Lugar.refri),
    Cosa('estufa_rosa', 'Cocina rosada con tetera', 160, lugar: Lugar.estufa),
    Cosa('estufa_menta', 'Cocina menta con sartén', 160, lugar: Lugar.estufa),
    Cosa('estufa_roja', 'Cocina roja', 170, lugar: Lugar.estufa),
    Cosa('cocina_lena', 'Cocina a leña', 260, lugar: Lugar.estufa),
    Cosa('estufa_moderna', 'Cocina moderna', 300, lugar: Lugar.estufa),
    Cosa('mesa_rosa', 'Mesa rosada', 90, lugar: Lugar.mesa),
    Cosa('mesa_menta', 'Mesa menta', 90, lugar: Lugar.mesa),
    Cosa('mesa_lila', 'Mesa lila', 90, lugar: Lugar.mesa),
    Cosa('mesa_amarilla', 'Mesa amarilla', 90, lugar: Lugar.mesa),
    Cosa('pared_cocina_lila', 'Azulejos lila', 70, lugar: Lugar.paredCocina),
    Cosa(
      'pared_cocina_durazno',
      'Azulejos durazno',
      70,
      lugar: Lugar.paredCocina,
    ),
    Cosa('piso_cocina_celeste', 'Piso celeste', 70, lugar: Lugar.pisoCocina),
    Cosa('piso_cocina_rosa', 'Piso rosado', 70, lugar: Lugar.pisoCocina),
    Cosa('repisa_especias', 'Repisa de especias', 60, lugar: Lugar.repisa),
    Cosa('repisa_plantitas', 'Repisa con plantitas', 70, lugar: Lugar.repisa),
    Cosa(
      'comedero_croquetas',
      'Platito con croquetas',
      50,
      lugar: Lugar.comedero,
    ),
    Cosa('comedero_atun', 'Platito con atún', 60, lugar: Lugar.comedero),
    Cosa('comedero_leche', 'Platito con leche', 40, lugar: Lugar.comedero),
    Cosa(
      'comedero_pasto',
      'Platito con pasto para gatos',
      40,
      lugar: Lugar.comedero,
    ),
    // Dormitorio
    Cosa('cama_lunas', 'Cama de lunas', 220, lugar: Lugar.cama),
    Cosa('cama_nubes', 'Cama de nubes', 220, lugar: Lugar.cama),
    Cosa('cama_flores', 'Cama de flores', 220, lugar: Lugar.cama),
    Cosa('cama_cuadros', 'Cama a cuadros', 200, lugar: Lugar.cama),
    Cosa('cama_huellitas', 'Cama de huellitas', 240, lugar: Lugar.cama),
    Cosa('cama_lucecitas', 'Cama con lucecitas', 450, lugar: Lugar.cama),
    Cosa('cama_dosel', 'Cama con dosel', 600, lugar: Lugar.cama),
    Cosa('ropero_lila', 'Ropero lila', 180, lugar: Lugar.ropero),
    Cosa('ropero_menta', 'Ropero menta', 180, lugar: Lugar.ropero),
    Cosa('ropero_rosa', 'Ropero rosado', 180, lugar: Lugar.ropero),
    Cosa('velador_lectura', 'Velador con libros', 90, lugar: Lugar.velador),
    Cosa(
      'velador_despertador',
      'Velador con despertador',
      70,
      lugar: Lugar.velador,
    ),
    Cosa('velador_cactus', 'Velador con cactus', 60, lugar: Lugar.velador),
    Cosa('pared_dorm_menta', 'Pared menta', 70, lugar: Lugar.paredDorm),
    Cosa('pared_dorm_durazno', 'Pared durazno', 70, lugar: Lugar.paredDorm),
    Cosa('piso_dorm_celeste', 'Alfombrado celeste', 80, lugar: Lugar.pisoDorm),
    Cosa('piso_dorm_lila', 'Alfombrado lila', 80, lugar: Lugar.pisoDorm),
    Cosa('cuadro_luna', 'Cuadro de la luna', 60, lugar: Lugar.cuadroCama),
    Cosa(
      'cuadro_gatitos',
      'Cuadro de los gatitos',
      80,
      lugar: Lugar.cuadroCama,
    ),
    // Jardín
    Cosa('arbol_naranjo', 'Naranjo', 200, lugar: Lugar.arbol),
    Cosa('arbol_limonero', 'Limonero', 200, lugar: Lugar.arbol),
    Cosa('arbol_durazno', 'Durazno', 220, lugar: Lugar.arbol),
    Cosa('flores_hortensias', 'Hortensias', 60, lugar: Lugar.flores),
    Cosa('flores_amapolas', 'Amapolas', 50, lugar: Lugar.flores),
    // Baño
    Cosa('tina_menta', 'Tina menta', 200, lugar: Lugar.tina),
    Cosa('tina_lila', 'Tina lila', 200, lugar: Lugar.tina),
    Cosa('tina_dorada', 'Tina dorada', 700, lugar: Lugar.tina),
    Cosa(
      'pared_bano_durazno',
      'Pared de baño durazno',
      60,
      lugar: Lugar.paredBano,
    ),
    Cosa(
      'pared_bano_cielo',
      'Pared de baño celeste',
      60,
      lugar: Lugar.paredBano,
    ),
    Cosa('piso_bano_lila', 'Baldosas lila', 60, lugar: Lugar.pisoBano),
    Cosa('piso_bano_menta', 'Baldosas menta', 60, lugar: Lugar.pisoBano),
    // Cuarto de juegos
    Cosa('piano', 'Piano', 900, lugar: Lugar.pelotero),
    Cosa('bateria', 'Batería', 650, lugar: Lugar.pelotero),
    Cosa('arpa', 'Arpa', 800, lugar: Lugar.pelotero),
    Cosa('rincon_lectura', 'Rincón de lectura', 350, lugar: Lugar.pelotero),
    Cosa('estante_libros', 'Estante de libros', 120, lugar: Lugar.estante),
    Cosa(
      'temporada_pesebre',
      'Pesebre',
      150,
      lugar: Lugar.temporada,
      fiesta: Festividad.navidad,
    ),
    Cosa(
      'temporada_pinata',
      'Piñata',
      120,
      lugar: Lugar.temporada,
      fiesta: Festividad.aniversario,
    ),

    // ---- Especiales: temas de la app y stickers para las notas ----
    Cosa('tema_sakura', 'Tema rosa sakura', 100, especial: Especial.tema),
    Cosa('tema_menta', 'Tema menta', 100, especial: Especial.tema),
    Cosa('tema_lavanda', 'Tema lavanda', 100, especial: Especial.tema),
    Cosa('tema_durazno', 'Tema durazno', 100, especial: Especial.tema),
    Cosa('tema_cielo', 'Tema cielo', 100, especial: Especial.tema),
    Cosa(
      'stickers_gatitos',
      'Stickers de gatitos',
      60,
      especial: Especial.stickers,
    ),
    Cosa(
      'stickers_comida',
      'Stickers de comida',
      60,
      especial: Especial.stickers,
    ),
    Cosa('stickers_amor', 'Stickers de amor', 60, especial: Especial.stickers),
    Cosa(
      'stickers_cielo',
      'Stickers del cielo',
      60,
      especial: Especial.stickers,
    ),

    // ---- Gatitos bebés para adoptar (cada uno elige su color) ----
    Cosa(
      'recetario_navidad',
      'Recetario de Navidad',
      120,
      especial: Especial.recetario,
      fiesta: Festividad.navidad,
    ),
    Cosa(
      'recetario_anio_nuevo_chino',
      'Recetario de Año Nuevo chino',
      120,
      especial: Especial.recetario,
      fiesta: Festividad.anioNuevoChino,
    ),
    Cosa(
      'recetario_bote_dragon',
      'Recetario del Bote del Dragón',
      120,
      especial: Especial.recetario,
      fiesta: Festividad.barcoDragon,
    ),
    Cosa(
      'recetario_medio_otono',
      'Recetario del Medio Otoño',
      120,
      especial: Especial.recetario,
      fiesta: Festividad.medioOtono,
    ),
    Cosa('bebe_naranja', 'Bebé naranja', 120, especial: Especial.bebe),
    Cosa('bebe_ragdoll', 'Bebé ragdoll', 120, especial: Especial.bebe),
    Cosa('bebe_atigrado', 'Bebé gris atigrado', 120, especial: Especial.bebe),
    Cosa('bebe_siames', 'Bebé siamés', 120, especial: Especial.bebe),
    Cosa('bebe_calico', 'Bebé calicó', 120, especial: Especial.bebe),
    Cosa('bebe_negrito', 'Bebé negrito', 120, especial: Especial.bebe),

    // ---- Ropa casual y formal (conjuntos) ----
    Cosa('camiseta', 'Camiseta a rayas', 50, parte: Parte.cuerpo),
    Cosa('poleron', 'Polerón con capucha', 70, parte: Parte.cuerpo),
    Cosa('overol', 'Overol de jean', 70, parte: Parte.cuerpo),
    Cosa('pijama', 'Pijama de puntitos', 60, parte: Parte.cuerpo),
    Cosa('pijama_estrellas', 'Pijama de estrellas', 60, parte: Parte.cuerpo),
    Cosa('pijama_rayas', 'Pijama a rayas', 60, parte: Parte.cuerpo),
    Cosa('pijama_corazones', 'Pijama de corazones', 60, parte: Parte.cuerpo),
    Cosa('pijama_dino', 'Pijama de dinosaurio', 80, parte: Parte.cuerpo),
    Cosa('traje', 'Traje con corbata', 120, parte: Parte.cuerpo),
    Cosa('esmoquin', 'Esmoquin', 150, parte: Parte.cuerpo),

    // ---- Más ropa: pijamas de personajes, suéteres, cárdigans, camisas ----
    Cosa(
      'pijama_murcielago',
      'Pijama de murcielaguito',
      90,
      parte: Parte.cuerpo,
    ),
    Cosa(
      'pijama_monstruo',
      'Pijama de monstruo gigante',
      90,
      parte: Parte.cuerpo,
    ),
    Cosa('pijama_principito', 'Pijama de principito', 90, parte: Parte.cuerpo),
    Cosa('pijama_ovejita', 'Pijama de ovejita', 70, parte: Parte.cuerpo),
    Cosa('pijama_franela', 'Pijama de franela', 60, parte: Parte.cuerpo),
    Cosa('sueter_tejido', 'Suéter tejido', 70, parte: Parte.cuerpo),
    Cosa('sueter_rombos', 'Suéter de rombos', 70, parte: Parte.cuerpo),
    Cosa('cardigan_cafe', 'Cárdigan café', 80, parte: Parte.cuerpo),
    Cosa('cardigan_celeste', 'Cárdigan celeste', 80, parte: Parte.cuerpo),
    Cosa('cardigan_lila', 'Cárdigan lila', 80, parte: Parte.cuerpo),
    Cosa('gabardina', 'Gabardina', 130, parte: Parte.cuerpo),
    Cosa('camisa_cuadros', 'Camisa a cuadros', 60, parte: Parte.cuerpo),
    Cosa('camisa_hawaiana', 'Camisa hawaiana', 60, parte: Parte.cuerpo),
    Cosa('camisa_tirantes', 'Camisa con tirantes', 80, parte: Parte.cuerpo),
    Cosa('buzo_deportivo', 'Buzo deportivo', 70, parte: Parte.cuerpo),
    Cosa('marinero', 'Traje de marinero', 100, parte: Parte.cuerpo),
    Cosa('conjunto_otono', 'Conjunto de otoño', 90, parte: Parte.cuerpo),

    // ---- Ropa de época y de otras culturas ----
    Cosa('hanfu', 'Hanfu', 160, parte: Parte.cuerpo, deEpoca: true),
    Cosa('guan', 'Moño con guan', 60, parte: Parte.cabeza, deEpoca: true),
    Cosa('kimono', 'Kimono', 160, parte: Parte.cuerpo, deEpoca: true),
    Cosa('hanbok', 'Hanbok', 160, parte: Parte.cuerpo, deEpoca: true),
    Cosa('poncho', 'Poncho de aguayo', 120, parte: Parte.cuerpo, deEpoca: true),
    Cosa('chullu', "Ch'ullu", 50, parte: Parte.cabeza, deEpoca: true),
    Cosa(
      'levita',
      'Levita victoriana',
      150,
      parte: Parte.cuerpo,
      deEpoca: true,
    ),
    Cosa(
      'sombrero_copa',
      'Sombrero de copa',
      70,
      parte: Parte.cabeza,
      deEpoca: true,
    ),
    Cosa(
      'armadura',
      'Armadura de caballero',
      180,
      parte: Parte.cuerpo,
      deEpoca: true,
    ),
    Cosa('casco', 'Casco con penacho', 80, parte: Parte.cabeza, deEpoca: true),
    Cosa('toga', 'Toga romana', 130, parte: Parte.cuerpo, deEpoca: true),
    Cosa('laurel', 'Corona de laurel', 60, parte: Parte.cabeza, deEpoca: true),

    // ---- De temporada (solo se compran en su festividad) ----
    // Comida de las fiestas (va en la mesa de la cocina).
    Cosa(
      'comida_uvas',
      'Las doce uvas',
      15,
      lugar: Lugar.comida,
      fiesta: Festividad.anioNuevo,
    ),
    Cosa(
      'comida_pescado_vapor',
      'Pescado al vapor',
      30,
      lugar: Lugar.comida,
      fiesta: Festividad.anioNuevoChino,
    ),
    Cosa(
      'comida_nian_gao',
      'Nian gao',
      20,
      lugar: Lugar.comida,
      fiesta: Festividad.anioNuevoChino,
    ),
    Cosa(
      'comida_bombones',
      'Bombones de corazón',
      20,
      lugar: Lugar.comida,
      fiesta: Festividad.sanValentin,
    ),
    Cosa(
      'comida_zongzi',
      'Zongzi',
      25,
      lugar: Lugar.comida,
      fiesta: Festividad.barcoDragon,
    ),
    Cosa(
      'comida_pavo',
      'Pavo al horno',
      35,
      lugar: Lugar.comida,
      fiesta: Festividad.accionGracias,
      otraFiesta: Festividad.navidad,
    ),
    Cosa(
      'comida_pie_calabaza',
      'Pie de calabaza',
      25,
      lugar: Lugar.comida,
      fiesta: Festividad.accionGracias,
    ),
    Cosa(
      'comida_picana',
      'Picana navideña',
      30,
      lugar: Lugar.comida,
      fiesta: Festividad.navidad,
    ),
    Cosa(
      'comida_paneton',
      'Panetón con chocolate',
      25,
      lugar: Lugar.comida,
      fiesta: Festividad.navidad,
    ),
    Cosa(
      'adorno_anio_nuevo',
      'Banderín de estrellas',
      60,
      lugar: Lugar.adorno,
      fiesta: Festividad.anioNuevo,
    ),
    Cosa(
      'temporada_globos_dorados',
      'Globos dorados',
      90,
      lugar: Lugar.temporada,
      fiesta: Festividad.anioNuevo,
    ),
    Cosa(
      'gorro_fiesta',
      'Gorrito de fiesta',
      70,
      parte: Parte.cabeza,
      fiesta: Festividad.anioNuevo,
    ),
    Cosa(
      'adorno_faroles_chinos',
      'Faroles rojos',
      60,
      lugar: Lugar.adorno,
      fiesta: Festividad.anioNuevoChino,
    ),
    Cosa(
      'temporada_mandarino',
      'Mandarino de la suerte',
      90,
      lugar: Lugar.temporada,
      fiesta: Festividad.anioNuevoChino,
    ),
    Cosa(
      'gorro_leon',
      'Gorro de león',
      70,
      parte: Parte.cabeza,
      fiesta: Festividad.anioNuevoChino,
    ),
    Cosa(
      'adorno_corazones',
      'Corazones colgantes',
      60,
      lugar: Lugar.adorno,
      fiesta: Festividad.sanValentin,
    ),
    Cosa(
      'temporada_oso_corazon',
      'Osito con corazón',
      90,
      lugar: Lugar.temporada,
      fiesta: Festividad.sanValentin,
    ),
    Cosa(
      'diadema',
      'Diadema de corazones',
      70,
      parte: Parte.cabeza,
      fiesta: Festividad.sanValentin,
    ),
    Cosa(
      'adorno_serpentinas',
      'Serpentinas',
      60,
      lugar: Lugar.adorno,
      fiesta: Festividad.carnaval,
    ),
    Cosa(
      'temporada_globos_agua',
      'Balde de globos de agua',
      90,
      lugar: Lugar.temporada,
      fiesta: Festividad.carnaval,
    ),
    Cosa(
      'antifaz',
      'Antifaz de carnaval',
      70,
      parte: Parte.cara,
      fiesta: Festividad.carnaval,
    ),
    Cosa(
      'adorno_huevitos',
      'Banderín de huevitos',
      60,
      lugar: Lugar.adorno,
      fiesta: Festividad.pascua,
    ),
    Cosa(
      'temporada_canasta_huevos',
      'Canasta de huevitos',
      90,
      lugar: Lugar.temporada,
      fiesta: Festividad.pascua,
    ),
    Cosa(
      'orejas_conejo',
      'Orejas de conejo',
      70,
      parte: Parte.cabeza,
      fiesta: Festividad.pascua,
    ),
    Cosa(
      'adorno_dragon',
      'Banderines de colores',
      60,
      lugar: Lugar.adorno,
      fiesta: Festividad.barcoDragon,
    ),
    Cosa(
      'temporada_barquito_dragon',
      'Barquito dragón',
      90,
      lugar: Lugar.temporada,
      fiesta: Festividad.barcoDragon,
    ),
    Cosa(
      'cordon',
      'Cordón de cinco colores',
      70,
      parte: Parte.cuello,
      fiesta: Festividad.barcoDragon,
    ),
    Cosa(
      'adorno_huellitas',
      'Banderín de huellitas',
      60,
      lugar: Lugar.adorno,
      fiesta: Festividad.diaDelGato,
    ),
    Cosa(
      'temporada_rascador',
      'Rascador',
      90,
      lugar: Lugar.temporada,
      fiesta: Festividad.diaDelGato,
    ),
    Cosa(
      'cascabel',
      'Collar con cascabel',
      70,
      parte: Parte.cuello,
      fiesta: Festividad.diaDelGato,
    ),
    Cosa(
      'adorno_via_lactea',
      'Vía Láctea con urracas',
      60,
      lugar: Lugar.adorno,
      fiesta: Festividad.qixi,
    ),
    Cosa(
      'temporada_farol_estrellas',
      'Farol de estrellas',
      90,
      lugar: Lugar.temporada,
      fiesta: Festividad.qixi,
    ),
    Cosa(
      'horquilla',
      'Florcita para la oreja',
      70,
      parte: Parte.cabeza,
      fiesta: Festividad.qixi,
    ),
    Cosa(
      'adorno_flores',
      'Guirnalda de flores',
      60,
      lugar: Lugar.adorno,
      fiesta: Festividad.primavera,
    ),
    Cosa(
      'temporada_regadera_flores',
      'Regadera con flores',
      90,
      lugar: Lugar.temporada,
      fiesta: Festividad.primavera,
    ),
    Cosa(
      'corona_flores',
      'Corona de flores',
      70,
      parte: Parte.cabeza,
      fiesta: Festividad.primavera,
    ),
    Cosa(
      'adorno_faroles_luna',
      'Farolitos de luna',
      60,
      lugar: Lugar.adorno,
      fiesta: Festividad.medioOtono,
    ),
    Cosa(
      'temporada_pastelitos_luna',
      'Pastelitos de luna',
      90,
      lugar: Lugar.temporada,
      fiesta: Festividad.medioOtono,
    ),
    Cosa(
      'bufanda_otono',
      'Bufanda de otoño',
      70,
      parte: Parte.cuello,
      fiesta: Festividad.medioOtono,
    ),
    Cosa(
      'adorno_murcielagos',
      'Murciélagos y telaraña',
      60,
      lugar: Lugar.adorno,
      fiesta: Festividad.halloween,
    ),
    Cosa(
      'temporada_calabaza',
      'Calabaza',
      90,
      lugar: Lugar.temporada,
      fiesta: Festividad.halloween,
    ),
    Cosa(
      'sombrero_brujo',
      'Sombrero de brujo',
      70,
      parte: Parte.cabeza,
      fiesta: Festividad.halloween,
    ),
    Cosa(
      'adorno_flores_moradas',
      'Flores moradas',
      60,
      lugar: Lugar.adorno,
      fiesta: Festividad.todosSantos,
    ),
    Cosa(
      'temporada_tantawawas',
      'Tantawawas',
      90,
      lugar: Lugar.temporada,
      fiesta: Festividad.todosSantos,
    ),
    Cosa(
      'adorno_navidad',
      'Guirnalda navideña',
      60,
      lugar: Lugar.adorno,
      fiesta: Festividad.navidad,
    ),
    Cosa(
      'temporada_arbolito',
      'Arbolito de Navidad',
      90,
      lugar: Lugar.temporada,
      fiesta: Festividad.navidad,
    ),
    Cosa(
      'gorro_santa',
      'Gorrito de Santa',
      70,
      parte: Parte.cabeza,
      fiesta: Festividad.navidad,
    ),
    Cosa(
      'adorno_aniversario',
      'Banderín de aniversario',
      60,
      lugar: Lugar.adorno,
      fiesta: Festividad.aniversario,
    ),
    Cosa(
      'temporada_pastel_aniversario',
      'Pastel de aniversario',
      90,
      lugar: Lugar.temporada,
      fiesta: Festividad.aniversario,
    ),
    Cosa(
      'corbatin_dorado',
      'Corbatín dorado',
      70,
      parte: Parte.cuello,
      fiesta: Festividad.aniversario,
    ),
    Cosa(
      'ventana_nieve',
      'Ventana con nieve',
      70,
      lugar: Lugar.ventana,
      fiesta: Festividad.navidad,
    ),
    // Más cosas para la tienda (generar_tienda_mas.py).
    Cosa(
      'alfombra_estrellas',
      'Alfombra de estrellas',
      80,
      lugar: Lugar.alfombra,
    ),
    Cosa('alfombra_menta', 'Alfombra menta', 50, lugar: Lugar.alfombra),
    Cosa(
      'alfombra_rayas_amarilla',
      'Alfombra a rayas amarillas',
      50,
      lugar: Lugar.alfombra,
    ),
    Cosa('sofa_durazno', 'Sofá durazno', 160, lugar: Lugar.sofa),
    Cosa(
      'pared_rayas_amarillas',
      'Pared de rayas amarillas',
      80,
      lugar: Lugar.pared,
    ),
    Cosa('mesa_durazno', 'Mesa durazno', 90, lugar: Lugar.mesa),
    Cosa('mesa_verde', 'Mesa verde', 90, lugar: Lugar.mesa),
    Cosa('repisa_frutas', 'Repisa con frutero', 60, lugar: Lugar.repisa),
    Cosa('piso_cocina_menta', 'Piso menta', 70, lugar: Lugar.pisoCocina),
    Cosa('cama_durazno', 'Cama durazno', 220, lugar: Lugar.cama),
    Cosa('cama_marino', 'Cama azul marino', 240, lugar: Lugar.cama),
    Cosa('ropero_amarillo', 'Ropero amarillo', 180, lugar: Lugar.ropero),
    Cosa('ropero_celeste', 'Ropero celeste', 180, lugar: Lugar.ropero),
    Cosa('cuadro_sol', 'Cuadro del sol', 60, lugar: Lugar.cuadroCama),
    Cosa(
      'cuadro_corazones',
      'Cuadro de corazones',
      70,
      lugar: Lugar.cuadroCama,
    ),
    Cosa('tina_celeste', 'Tina celeste', 200, lugar: Lugar.tina),
    Cosa('toallas_colores', 'Toallas de colores', 35, lugar: Lugar.toallero),
    Cosa('tapete_estrellas', 'Tapete de estrellas', 45, lugar: Lugar.tapete),
    Cosa('camita_amarilla', 'Camita cojín amarilla', 60, lugar: Lugar.camita),
    Cosa('camita_menta', 'Camita cojín menta', 60, lugar: Lugar.camita),

    // Más accesorios para los gatitos grandes (generar_accesorios.py).
    Cosa('lentes_redondos', 'Lentes redondos dorados', 70, parte: Parte.cara),
    Cosa('lentes_corazon', 'Lentes de corazón', 70, parte: Parte.cara),
    Cosa('lentes_estrella', 'Lentes de estrella', 70, parte: Parte.cara),
    Cosa('lentes_pasta', 'Lentes azules de pasta', 60, parte: Parte.cara),
    Cosa('monoculo', 'Monóculo', 90, parte: Parte.cara),
    Cosa('antifaz_dormir', 'Antifaz para dormir', 50, parte: Parte.cara),
    Cosa('audifonos', 'Audífonos', 80, parte: Parte.cabeza),
    Cosa('cuernos_reno', 'Cuernitos de reno', 60, parte: Parte.cabeza),
    Cosa('tiara', 'Tiara de estrellas', 90, parte: Parte.cabeza),
    Cosa('girasol', 'Girasol en la oreja', 45, parte: Parte.cabeza),
    Cosa('collar_perlas', 'Collar de perlas', 90, parte: Parte.cuello),
    Cosa('corbata', 'Corbata azul', 50, parte: Parte.cuello),
    Cosa('collar_corazon', 'Collar con corazón', 60, parte: Parte.cuello),
    Cosa('collar_estrella', 'Collar con estrellita', 60, parte: Parte.cuello),

    // Accesorios chiquitos para los gatitos bebés (`mini_`, ver
    // [Cosa.paraBebe]).
    Cosa('mini_lentes', 'Lentitos para bebé', 40, parte: Parte.cara),
    Cosa('mini_lentes_sol', 'Lentitos de sol para bebé', 50, parte: Parte.cara),
    Cosa('mini_lacito', 'Lacito para bebé', 30, parte: Parte.cabeza),
    Cosa('mini_corona', 'Coronita para bebé', 60, parte: Parte.cabeza),
    Cosa('mini_gorrito', 'Gorrito para bebé', 40, parte: Parte.cabeza),
    Cosa('mini_flor', 'Florcita para bebé', 30, parte: Parte.cabeza),
    Cosa('mini_cascabel', 'Cascabel para bebé', 35, parte: Parte.cuello),
    Cosa('mini_bufanda', 'Bufandita para bebé', 40, parte: Parte.cuello),

    // ---- Ropa para los bebés ----
    Cosa('mini_enterito_osito', 'Enterito de osito', 45, parte: Parte.cuerpo),
    Cosa(
      'mini_pijamita_estrellas',
      'Pijamita de estrellas',
      40,
      parte: Parte.cuerpo,
    ),
    Cosa(
      'mini_enterito_pollito',
      'Enterito de pollito',
      45,
      parte: Parte.cuerpo,
    ),
    Cosa('mini_overolcito', 'Overolcito', 40, parte: Parte.cuerpo),
    Cosa('mini_suetercito', 'Suetercito tejido', 40, parte: Parte.cuerpo),
    Cosa('mini_enterito_rayas', 'Enterito a rayas', 35, parte: Parte.cuerpo),
    Cosa(
      'mini_enterito_reno',
      'Enterito de renito',
      45,
      parte: Parte.cuerpo,
      fiesta: Festividad.navidad,
    ),
    Cosa(
      'mini_gorro_santa',
      'Gorrito de Santa para bebé',
      35,
      parte: Parte.cabeza,
      fiesta: Festividad.navidad,
    ),

    // ---- Ropa de fiestas: solo se compra en su fecha ----
    Cosa(
      'pijama_reno',
      'Pijama de renito',
      90,
      parte: Parte.cuerpo,
      fiesta: Festividad.navidad,
    ),
    Cosa(
      'bufanda_navidad',
      'Bufanda navideña',
      50,
      parte: Parte.cuello,
      fiesta: Festividad.navidad,
    ),
    Cosa(
      'chaqueta_roja',
      'Chaqueta roja de Año Nuevo',
      100,
      parte: Parte.cuerpo,
      fiesta: Festividad.anioNuevoChino,
    ),
    Cosa(
      'sueter_cupido',
      'Suéter de Cupido',
      90,
      parte: Parte.cuerpo,
      fiesta: Festividad.sanValentin,
    ),
    Cosa(
      'disfraz_calabaza',
      'Disfraz de calabaza',
      100,
      parte: Parte.cuerpo,
      fiesta: Festividad.halloween,
    ),

    // ---- Conjuntos de pareja: se los ponen los dos gatitos ----
    Cosa(
      'sueter_medio_corazon',
      'Suéteres de medio corazón',
      150,
      parte: Parte.cuerpo,
      deDos: true,
    ),
    Cosa(
      'pijamas_pareja',
      'Pijamas iguales a cuadros',
      140,
      parte: Parte.cuerpo,
      deDos: true,
    ),
    Cosa(
      'gorros_pareja',
      'Gorritos de lana iguales',
      80,
      parte: Parte.cabeza,
      deDos: true,
    ),
    Cosa(
      'bufandas_pareja',
      'Bufandas iguales',
      70,
      parte: Parte.cuello,
      deDos: true,
    ),
  ];

  static Cosa? porId(String? id) {
    if (id == null) return null;
    for (final c in cosas) {
      if (c.id == id) return c;
    }
    return null;
  }

  static List<Cosa> de(Lugar lugar) =>
      cosas.where((c) => c.lugar == lugar).toList();

  static List<Cosa> get ropa =>
      cosas.where((c) => c.esRopa && !c.paraBebe).toList();

  /// Los accesorios para los gatitos bebés.
  static List<Cosa> get ropaBebe => cosas.where((c) => c.paraBebe).toList();

  /// La cosa que abre [cuarto] (null para la sala, que ya viene).
  static Cosa? abre(Cuarto cuarto) => porId(cuarto.idCompra);

  /// Stickers de cada paquete (PNG en `assets/notas/sticker_<nombre>.png`).
  static const stickersDe = {
    'stickers_gatitos': ['cara_naranja', 'cara_ragdoll', 'pescadito', 'ovillo'],
    'stickers_comida': ['pizza', 'onigiri', 'boba', 'helado'],
    'stickers_amor': ['carta', 'anillo', 'beso', 'globo'],
    'stickers_cielo': ['luna', 'nube', 'arcoiris', 'sol'],
  };

  static List<Cosa> get especiales => cosas
      .where(
        (c) => c.esEspecial && !c.esBebe && c.especial != Especial.recetario,
      )
      .toList();

  static List<Cosa> get bebes => cosas.where((c) => c.esBebe).toList();

  /// Los recetarios (se venden en su fiesta y abren recetas en la cocina).
  static List<Cosa> get recetarios =>
      cosas.where((c) => c.especial == Especial.recetario).toList();

  /// Las recetas que abre el recetario [c].
  static List<Receta> recetasDe(Cosa c) =>
      Receta.values.where((r) => r.recetario == c.id).toList();
}

/// Estado de la casita: `couples/{id}/casita/estado`.
class EstadoCasita {
  const EstadoCasita({
    this.pescaditos = 0,
    this.tenemos = const {},
    this.comidas = const {},
    this.semillas = const {},
    this.puestos = const {},
    this.ropa = const {},
    this.ropaDueno = const {},
    this.foto,
    this.fotoJpg,
    this.regalos = const {},
    this.meta,
    this.ahorrado = 0,
    this.aportes = const {},
    this.propuesta,
    this.nombres = const {},
    this.sembrado = const {},
    this.avisarCosecha,
    this.despensa = const {},
    this.cocinado,
    this.cocinadoEn,
    this.cocinadoServidoEn,
    this.reparto,
    this.olla,
    this.libro = const {},
    this.pan,
    this.maceta = Maceta.nueva,
    this.antojo,
    this.oferta,
    this.refri = const [],
    this.mascotas = const {},
    this.ultimaComida,
  });

  static const vacio = EstadoCasita();

  /// Las notitas pegadas en el refri (la última va al final).
  final List<NotitaRefri> refri;

  /// Cuánto le dieron de comer a cada [Mascota].
  final Map<Mascota, Comidita> mascotas;

  /// A quién le dieron de comer la última vez y quién (para el aviso):
  /// `(mascota, uid, día)`.
  final ({Mascota que, String por, String dia})? ultimaComida;

  Comidita comidita(Mascota m) => mascotas[m] ?? Comidita.nada;

  /// El pan desde cero: la masa que amasaron y que está creciendo (null si
  /// no hay).
  final PanCasero? pan;

  /// La maceta que crece cuando la riegan los dos en la semana.
  final Maceta maceta;

  /// Lo que a uno se le antojó y le pidió a la pareja (null si nada).
  final Antojo? antojo;

  /// El día (hora universal) en que ya aprovecharon la oferta de la tienda.
  final String? oferta;

  /// Monedero compartido de la pareja.
  final int pescaditos;

  /// Ids de lo que ya compraron.
  final Set<String> tenemos;

  /// Cuántas porciones quedan de cada comida: `{comida_donas: 2}`.
  final Map<String, int> comidas;

  /// Cuántas semillas quedan sin sembrar: `{tomatera: 3}`.
  final Map<String, int> semillas;

  /// Qué hay puesto en cada lugar. Un `''` es "quitado"; si falta la clave
  /// se usa [Lugar.inicial].
  final Map<String, String> puestos;

  /// Ropa de cada gatito: `{naranja: {cabeza: 'gorrito'}, blanco: {...}}`.
  final Map<String, Map<String, String>> ropa;

  /// A qué gatito pertenece cada prenda: `{gorrito: 'naranja'}`. Las
  /// prendas viejas sin dueño siguen siendo de los dos.
  final Map<String, String> ropaDueno;

  /// Su foto pixelada para el cuadro: [Casita.fotoAncho] × [Casita.fotoAlto]
  /// colores ARGB, fila por fila. `null` si no subieron ninguna.
  final List<int>? foto;

  /// Su foto de verdad para el cuadro (JPG chiquito, sin pixelar). Si está,
  /// se usa en vez de [foto].
  final Uint8List? fotoJpg;

  /// Hay alguna foto en el cuadro (de verdad o pixelada, de antes).
  bool get hayFoto => fotoJpg != null || foto != null;

  /// La última foto leída: así no se vuelve a decodificar (ni parpadea) cada
  /// vez que cambia otra cosa del estado.
  static String? _ultimoJpg;
  static Uint8List? _ultimosBytes;

  static Uint8List? _bytesDe(Object? b64) {
    if (b64 is! String || b64.isEmpty) return null;
    if (b64 == _ultimoJpg) return _ultimosBytes;
    try {
      final bytes = base64Decode(b64);
      _ultimoJpg = b64;
      _ultimosBytes = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  /// Regalos sorpresa todavía envueltos, por id de la [Cosa].
  final Map<String, Regalo> regalos;

  /// Alcancía: id de la [Cosa] para la que están ahorrando juntos.
  final String? meta;

  /// Pescaditos que ya guardaron en la alcancía. Siguen en el monedero,
  /// pero apartados: "Yo lo compro" no los puede gastar en otra cosa.
  final int ahorrado;

  /// Cuánto puso cada uno en la alcancía: `{uid: pescaditos}`.
  final Map<String, int> aportes;

  /// Los pescaditos que se pueden gastar (los que no están en la alcancía).
  int get libres => (pescaditos - ahorrado).clamp(0, pescaditos);

  /// ¿La alcancía ya tiene todo lo que cuesta la meta? Entonces se le pide
  /// el sí a la pareja para comprarla.
  bool get alcanciaLlena => switch (metaCosa) {
    final m? => ahorrado >= m.precio,
    _ => false,
  };

  /// Lo que se puede gastar en [c]: si es la meta, también lo ahorrado.
  int paraGastarEn(Cosa c) => c.id == meta ? pescaditos : libres;

  /// Compra que uno quiso hacer en pareja, esperando el sí del otro.
  /// Usa [pendiente]: esta puede quedar vieja si ya la compraron.
  final Propuesta? propuesta;

  /// La propuesta que de verdad sigue esperando: si ya tienen esa cosa
  /// (la compraron por otro lado), no hay nada que aprobar.
  Propuesta? get pendiente => switch (propuesta) {
    final p?
        when p.queCosa != null &&
            (p.queCosa!.esComida || p.queCosa!.semilla || !tiene(p.queCosa!)) =>
      p,
    _ => null,
  };

  /// Nombres de los gatitos bebés: `{calico: 'Mochi'}`.
  final Map<String, String> nombres;

  /// Cuándo se sembró cada semilla (id de la [Cosa] → milisegundos).
  final Map<String, int> sembrado;

  /// Cuándo toca avisar que hay algo para cosechar.
  final DateTime? avisarCosecha;

  /// Lo que recogieron del huerto: `{tomate: 3}` (por [Ingrediente.name]).
  final Map<String, int> despensa;

  /// Lo último que cocinaron con lo del huerto, y cuándo (milisegundos).
  final Receta? cocinado;
  final int? cocinadoEn;

  /// Cuándo les dieron ese plato a los gatitos (milisegundos), si ya se lo
  /// dieron. Un plato nuevo (cocinadoEn mayor) vuelve a estar listo.
  final int? cocinadoServidoEn;

  /// La última semana en que recibieron la caja del repartidor (el lunes,
  /// "yyyy-MM-dd"; ver [Repartidor.semana]).
  final String? reparto;

  /// Lo que uno de los dos puso a cocinar y espera que el otro pique.
  /// Usa [ollaEn]: una olla de hace más de un día ya no cuenta.
  final Olla? olla;

  /// La olla que de verdad sigue esperando ayuda.
  Olla? ollaEn(DateTime ahora) => switch (olla) {
    final o?
        when ahora.millisecondsSinceEpoch - o.en < Olla.espera.inMilliseconds =>
      o,
    _ => null,
  };

  /// Libro de recetas: lo que ya cocinaron juntos, cuántas veces y cuándo.
  final Map<Receta, EntradaLibro> libro;

  /// ¿El repartidor está tocando la puerta? Llega cada lunes, y solo si ya
  /// tienen cocina (donde se guarda lo que trae).
  bool repartidorEsperando(DateTime ahora) =>
      abierto(Cuarto.cocina) && reparto != Repartidor.semana(ahora);

  /// Cuánto hay de [i] en la despensa.
  int hay(Ingrediente i) => despensa[i.name] ?? 0;

  bool puedeCocinar(Receta r) =>
      r.ingredientes.entries.every((e) => hay(e.key) >= e.value);

  /// Lo que les falta para [r]: `{queso: 1}` (vacío si alcanza).
  Map<Ingrediente, int> faltan(Receta r) => {
    for (final e in r.ingredientes.entries)
      if (hay(e.key) < e.value) e.key: e.value - hay(e.key),
  };

  /// ¿Sale en el menú de la cocina? (ver [Receta.disponible]).
  bool disponible(Receta r, DateTime hoy) => r.disponible(this, hoy);

  /// Lo del huerto que ya creció y se puede recoger.
  List<Cosa> cosechables([DateTime? ahora]) => [
    for (final l in Cuarto.huerto.lugares)
      if (puesto(l) case final c?
          when Ingrediente.deSemilla(c.id) != null &&
              sembrado.containsKey(c.id) &&
              etapa(c, ahora) == 2)
        c,
  ];

  /// Lo que comen en [comida]: lo que cocinaron con lo del huerto (si es
  /// para esa comida y lo hicieron hace menos de [Receta.dura]) o null si
  /// comen lo de siempre ([Comida.dibujo]).
  Receta? platoDe(Comida comida, DateTime ahora) {
    final r = cocinado;
    final en = cocinadoEn;
    if (r == null || en == null || !r.comidas.contains(comida)) return null;
    final hace = ahora.millisecondsSinceEpoch - en;
    return hace >= 0 && hace < Receta.dura.inMilliseconds ? r : null;
  }

  /// El plato que cocinaron y todavía no les han dado a los gatitos (vale
  /// durante [Receta.dura]), o null si no hay o ya se lo comieron.
  Receta? platoParaDar(DateTime ahora) {
    final r = cocinado;
    final en = cocinadoEn;
    if (r == null || en == null) return null;
    if (cocinadoServidoEn case final s? when s >= en) return null;
    final hace = ahora.millisecondsSinceEpoch - en;
    return hace >= 0 && hace < Receta.dura.inMilliseconds ? r : null;
  }

  /// "sopa de tomate del huerto" o "pancito con leche".
  String nombrePlato(Comida comida, DateTime ahora) =>
      switch (platoDe(comida, ahora)) {
        final r? => '${r.nombre} del huerto',
        null => comida.nombre,
      };

  /// Quién cocina hoy: se turnan día por medio (el otro le ayuda).
  static String quienCocina(DateTime ahora) =>
      DateTime.utc(ahora.year, ahora.month, ahora.day).millisecondsSinceEpoch ~/
              Duration.millisecondsPerDay %
              2 ==
          0
      ? 'naranja'
      : 'blanco';

  static String otro(String gatito) =>
      gatito == 'naranja' ? 'blanco' : 'naranja';

  /// Para qué comida cocinan a esta hora (a las 12 el almuerzo, a las 18
  /// la cena).
  static Comida queCocinan(DateTime ahora) =>
      ahora.hour < 15 ? Comida.almuerzo : Comida.cena;

  /// Cuánto tarda en crecer una semilla: brote, plantita y lista.
  static const diaDeCrecer = Duration(days: 1);

  /// Cuándo avisar de la próxima cosecha de huerto (la más temprana). Si
  /// se pasa [despuesDe], solo cuenta lo que todavía no está listo: así no
  /// se repite el aviso de algo que ya se avisó.
  static DateTime? proximaCosecha(
    Map<String, int> sembrado, [
    DateTime? despuesDe,
  ]) {
    final desde = despuesDe?.millisecondsSinceEpoch;
    int? menor;
    for (final e in sembrado.entries) {
      if (Ingrediente.deSemilla(e.key) == null) continue;
      final t = e.value + 2 * diaDeCrecer.inMilliseconds;
      if (desde != null && t <= desde) continue;
      if (menor == null || t < menor) menor = t;
    }
    return menor == null ? null : DateTime.fromMillisecondsSinceEpoch(menor);
  }

  /// 0 = brote, 1 = plantita, 2 = ya creció (o no es semilla).
  int etapa(Cosa c, [DateTime? ahora]) {
    final desde = sembrado[c.id];
    if (!c.semilla || desde == null) return 2;
    final pasado = (ahora ?? DateTime.now()).millisecondsSinceEpoch - desde;
    return (pasado ~/ diaDeCrecer.inMilliseconds).clamp(0, 2);
  }

  /// Los bebés que adoptaron, en el orden del catálogo.
  List<Cosa> get bebes => [
    for (final c in Catalogo.bebes)
      if (tenemos.contains(c.id)) c,
  ];

  /// Los bebés que andan por [cuarto] a esta hora: cada uno elige un
  /// cuarto abierto "al azar" y se cambia cada cuarto de hora.
  List<Cosa> bebesEn(Cuarto cuarto, [DateTime? ahora]) {
    final abiertos = [
      for (final c in Cuarto.values)
        if (abierto(c)) c,
    ];
    if (!abiertos.contains(cuarto)) return const [];
    final rato =
        (ahora ?? DateTime.now()).millisecondsSinceEpoch ~/
        const Duration(minutes: 15).inMilliseconds;
    // Si tienen cuarto de juegos, la mitad de las veces andan ahí.
    Cuarto dondeAnda(int i) =>
        abierto(Cuarto.juegos) && _azar(i + 50, rato) % 2 == 0
        ? Cuarto.juegos
        : abiertos[_azar(i, rato) % abiertos.length];
    return [
      for (final (i, b) in bebes.indexed)
        if (dondeAnda(i) == cuarto) b,
    ];
  }

  static int _azar(int i, int rato) {
    var h = (i + 3) * 2654435761 ^ rato * 40503;
    h = (h ^ (h >> 15)) * 2246822519;
    return (h ^ (h >> 13)) & 0x7fffffff;
  }

  String? nombreDe(Cosa bebe) {
    final n = nombres[bebe.colorBebe]?.trim();
    return n == null || n.isEmpty ? null : n;
  }

  /// La meta de la alcancía, si todavía no la compraron.
  Cosa? get metaCosa => switch (Catalogo.porId(meta)) {
    final c? when c.esComida || c.semilla || !tiene(c) => c,
    _ => null,
  };

  /// Regalos envueltos que le dejaron a [uid] (para abrir).
  List<(Cosa, Regalo)> regalosPara(String uid) => [
    for (final e in regalos.entries)
      if (e.value.de != uid)
        if (Catalogo.porId(e.key) case final c?) (c, e.value),
  ];

  /// ¿[c] es un regalo que todavía no abren?
  bool envuelto(Cosa c) => regalos.containsKey(c.id);

  factory EstadoCasita.fromMap(Map<String, dynamic>? d) {
    if (d == null) return vacio;
    Map<String, String> strings(Object? m) => {
      for (final e in ((m as Map?) ?? const {}).entries)
        if (e.value is String) e.key as String: e.value as String,
    };
    return EstadoCasita(
      pescaditos: (d['pescaditos'] as num?)?.toInt() ?? 0,
      tenemos: {...((d['tenemos'] as List?) ?? const []).whereType<String>()},
      comidas: {
        for (final e in ((d['comidas'] as Map?) ?? const {}).entries)
          if (e.value is num) e.key as String: (e.value as num).toInt(),
      },
      semillas: {
        for (final e in ((d['semillas'] as Map?) ?? const {}).entries)
          if (e.value is num && (e.value as num) > 0)
            e.key as String: (e.value as num).toInt(),
      },
      puestos: strings(d['puestos']),
      ropa: {
        for (final e in ((d['ropa'] as Map?) ?? const {}).entries)
          e.key as String: strings(e.value),
      },
      ropaDueno: strings(d['ropaDueno']),
      regalos: {
        for (final e in ((d['regalos'] as Map?) ?? const {}).entries)
          if (e.value is Map)
            e.key as String: Regalo.fromMap(
              Map<String, dynamic>.from(e.value as Map),
            ),
      },
      meta: d['meta'] as String?,
      ahorrado: (d['ahorrado'] as num?)?.toInt() ?? 0,
      aportes: {
        for (final e in ((d['aportes'] as Map?) ?? const {}).entries)
          if (e.value is num && (e.value as num) > 0)
            e.key as String: (e.value as num).toInt(),
      },
      nombres: strings(d['bebes']),
      sembrado: {
        for (final e in ((d['sembrado'] as Map?) ?? const {}).entries)
          if (e.value is num) e.key as String: (e.value as num).toInt(),
      },
      avisarCosecha: switch (d['avisarCosecha']) {
        final Timestamp t => t.toDate(),
        final DateTime t => t,
        final num n => DateTime.fromMillisecondsSinceEpoch(n.toInt()),
        _ => null,
      },
      despensa: {
        for (final e in ((d['despensa'] as Map?) ?? const {}).entries)
          if (e.value is num && (e.value as num) > 0)
            e.key as String: (e.value as num).toInt(),
      },
      cocinado: switch (d['cocinado']) {
        {'receta': final String r} => Receta.values.asNameMap()[r],
        _ => null,
      },
      cocinadoEn: switch (d['cocinado']) {
        {'en': final num en} => en.toInt(),
        _ => null,
      },
      cocinadoServidoEn: switch (d['cocinado']) {
        {'servidoEn': final num s} => s.toInt(),
        _ => null,
      },
      reparto: d['reparto'] as String?,
      olla: Olla.fromMap(d['cocinando']),
      pan: PanCasero.fromMap(d['pan']),
      maceta: Maceta.fromMap(d['maceta']),
      antojo: Antojo.fromMap(d['antojo']),
      oferta: d['oferta'] as String?,
      refri: [
        for (final n in (d['refri'] as List?) ?? const [])
          ?NotitaRefri.fromMap(n),
      ],
      mascotas: {
        for (final m in Mascota.values)
          if ((d['mascotas'] as Map?)?[m.name] case final x?)
            m: Comidita.fromMap(x),
      },
      ultimaComida: switch ((d['mascotas'] as Map?)?['ultima']) {
        {
          'que': final String q,
          'por': final String por,
          'dia': final String dia,
        }
            when Mascota.deNombre(q) != null =>
          (que: Mascota.deNombre(q)!, por: por, dia: dia),
        _ => null,
      },
      libro: {
        for (final e in ((d['libro'] as Map?) ?? const {}).entries)
          if (Receta.values.asNameMap()[e.key] case final r?)
            if (EntradaLibro.fromMap(e.value) case final l?) r: l,
      },
      propuesta: d['propuesta'] is Map
          ? Propuesta.fromMap(Map<String, dynamic>.from(d['propuesta'] as Map))
          : null,
      foto: switch (d['foto']) {
        final List l
            when l.length == Casita.fotoAncho * Casita.fotoAlto &&
                l.every((c) => c is int) =>
          l.cast<int>(),
        _ => null,
      },
      fotoJpg: _bytesDe(d['fotoJpg']),
    );
  }

  /// Cuántas porciones quedan de [c] (comida). Las comidas viejas que solo
  /// están en [tenemos] cuentan como una.
  int comidasDe(Cosa c) => comidas[c.id] ?? (tenemos.contains(c.id) ? 1 : 0);

  /// Cuántas semillas de [c] quedan sin sembrar.
  int semillasDe(Cosa c) => semillas[c.id] ?? 0;

  /// Cuántas unidades quedan de [c]. Comida y semillas llevan contador; lo
  /// demás es una sola compra.
  int unidadesDe(Cosa c) => c.esComida
      ? comidasDe(c)
      : c.semilla
      ? semillasDe(c)
      : (tiene(c) ? 1 : 0);

  /// Gatito dueño de [c], si la prenda es nueva.
  String? duenoDe(Cosa c) => c.deDos ? null : ropaDueno[c.id];

  bool tiene(Cosa c) {
    if (c.gratis) return true;
    if (c.esComida) return comidasDe(c) > 0;
    if (c.semilla) {
      return semillasDe(c) > 0 ||
          sembrado.containsKey(c.id) ||
          regalos.containsKey(c.id);
    }
    return tenemos.contains(c.id);
  }

  /// ¿Ya abrieron este cuarto?
  bool abierto(Cuarto c) => c.precio == 0 || tenemos.contains(c.idCompra);

  /// Lo que se ve en [lugar] (o null si está vacío).
  Cosa? puesto(Lugar lugar) {
    final id = puestos.containsKey(lugar.name)
        ? puestos[lugar.name]
        : lugar.inicial;
    final cosa = Catalogo.porId(id);
    if (cosa == null || !tiene(cosa)) {
      return lugar.siempreLleno ? Catalogo.porId(lugar.inicial) : null;
    }
    return cosa;
  }

  /// La prenda que lleva [gatito] en [parte].
  Cosa? prenda(String gatito, Parte parte) {
    final cosa = Catalogo.porId(ropa[gatito]?[parte.name]);
    if (cosa == null || !cosa.esRopa || !tiene(cosa)) return null;
    if (cosa.paraBebe != gatito.startsWith('bebe_')) return null;
    final dueno = cosa.deDos ? null : ropaDueno[cosa.id];
    return dueno == null || dueno == gatito ? cosa : null;
  }

  /// ¿Algún gatito lleva puesta esta prenda?
  List<String> quienLleva(Cosa c) => [
    for (final g in quienesPuedenUsar(c))
      if (prenda(g, c.parte!)?.id == c.id) g,
  ];

  /// Quiénes se pueden poner [c]: los gatitos grandes, o los bebés que
  /// adoptaron si es un accesorio de bebé.
  List<String> quienesPuedenUsar(Cosa c) =>
      c.paraBebe ? [for (final b in bebes) b.id] : const ['naranja', 'blanco'];

  /// Lo que lleva puesto el gatito bebé [bebe]: la ropita primero y encima
  /// lo del cuello, la cara y la cabeza.
  List<Cosa> accesoriosDe(Cosa bebe) => [
    for (final p in const [
      Parte.cuerpo,
      Parte.cuello,
      Parte.cara,
      Parte.cabeza,
    ])
      ?prenda(bebe.id, p),
  ];

  bool enUso(Cosa c) => c.esRopa
      ? quienLleva(c).isNotEmpty
      : c.esCuarto || c.esEspecial
      ? tiene(c)
      : puesto(c.lugar!)?.id == c.id;

  /// Stickers de los paquetes que compraron (además de los de siempre).
  List<String> get stickersExtra => [
    for (final e in Catalogo.stickersDe.entries)
      if (tenemos.contains(e.key)) ...e.value,
  ];

  /// Temas de la app que pueden usar (el clásico siempre).
  List<String> get temas => [
    'clasico',
    for (final c in Catalogo.cosas)
      if (c.especial == Especial.tema && tenemos.contains(c.id)) c.claveTema,
  ];

  /// ¿Los gatitos duermen en este cuarto? De noche, si hay camita (en la
  /// sala) o cama (en el dormitorio).
  bool duermen(Cuarto cuarto, Momento momento) =>
      momento == Momento.noche &&
      switch (cuarto) {
        Cuarto.sala => puesto(Lugar.camita) != null,
        Cuarto.dormitorio => puesto(Lugar.cama) != null,
        _ => false,
      };

  /// Dónde duermen de noche: en la cama del dormitorio o en la camita de
  /// la sala (null si no tienen ninguna).
  Cuarto? get dondeDuermen {
    if (abierto(Cuarto.dormitorio) && puesto(Lugar.cama) != null) {
      return Cuarto.dormitorio;
    }
    return puesto(Lugar.camita) != null ? Cuarto.sala : null;
  }

  /// El cuarto abierto al azar donde andan de día (cambia cada media hora).
  Cuarto _cuartoDelRato(int rato) {
    final abiertos = [
      for (final c in Cuarto.values)
        if (abierto(c)) c,
    ];
    return abiertos[_azar(99, rato) % abiertos.length];
  }

  /// ¿Se puede hacer [e]? (Que esté abierto su cuarto y tengan lo que
  /// hace falta: la tina para bañarse, dónde dormir para la siesta.)
  bool sePuede(Escena e) => switch (e) {
    Escena.bano => abierto(Cuarto.bano) && puesto(Lugar.tina) != null,
    Escena.siesta => dondeDuermen != null,
    Escena.estrellas => abierto(Cuarto.jardin) || abierto(Cuarto.terraza),
    _ => abierto(e.cuarto),
  };

  /// Dónde pasa [e]: la siesta, donde duermen; lo demás, en su cuarto.
  Cuarto cuartoDe(Escena e) => switch (e) {
    Escena.siesta => dondeDuermen ?? Cuarto.sala,
    // Si tienen terraza, ven las estrellas allá arriba.
    Escena.estrellas when abierto(Cuarto.terraza) => Cuarto.terraza,
    _ => e.cuarto,
  };

  /// La rutina del día, hora por hora (si se puede; si no, un rato libre).
  static Escena? _rutina(int hora) => switch (hora) {
    7 => Escena.bano,
    8 => Escena.desayuno,
    9 => Escena.besitos,
    12 || 18 => Escena.cocinando,
    13 => Escena.almuerzo,
    14 || 15 => Escena.siesta,
    16 || 17 => Escena.picnic,
    19 => Escena.cena,
    20 || 21 => Escena.drama,
    _ => null,
  };

  /// Qué están haciendo juntos los gatitos grandes (null si nada en
  /// especial: sentaditos o durmiendo). Siguen una rutina:
  ///
  /// - De 0 a 2 el naranja se levanta a comer a la cocina mientras el
  ///   blanco duerme (si hay cocina y dónde dormir). Hasta las 7 duermen.
  /// - 7 bañito, 8 desayuno, 9 besitos, 12 cocinan y 13 almuerzan, 14 y 15 siesta,
  ///   16 y 17 picnic, 18 cocinan y 19 cenan, 20 ven su drama, 21 ven las
  ///   estrellas en el jardín (si no hay jardín, siguen con el drama), y
  ///   desde las 22 duermen.
  /// - En los ratos libres (o si no tienen el cuarto de la rutina) hacen
  ///   algo en el cuarto donde andan.
  Escena? escena([DateTime? ahora]) {
    final hora = ahora ?? DateTime.now();
    final h = hora.hour;
    if (h < 2) {
      return abierto(Cuarto.cocina) && dondeDuermen != null
          ? Escena.medianoche
          : null;
    }
    if (h < 7 || h >= 22) return null;
    if (h == 21 && sePuede(Escena.estrellas)) return Escena.estrellas;
    if (_rutina(h) case final e? when sePuede(e)) return e;
    if (h >= 20) return null;
    final rato =
        hora.millisecondsSinceEpoch ~/
        const Duration(minutes: 30).inMilliseconds;
    final cuarto = _cuartoDelRato(rato);
    final opciones = [
      for (final e in Escena.values)
        if (e.cuarto == cuarto && e.libre) e,
    ];
    if (opciones.isEmpty || _azar(98, rato) % 4 == 0) return null;
    return opciones[_azar(97, rato) % opciones.length];
  }

  /// En qué cuarto andan los gatitos grandes (para la casa en corte): el
  /// de su [escena]; si no, de noche donde duermen (o la sala), y de día
  /// un cuarto abierto al azar que cambia cada media hora.
  Cuarto dondeEstan([DateTime? ahora]) {
    final hora = ahora ?? DateTime.now();
    if (escena(hora) case final e?) return cuartoDe(e);
    if (Momento.de(hora) == Momento.noche) return dondeDuermen ?? Cuarto.sala;
    return _cuartoDelRato(
      hora.millisecondsSinceEpoch ~/ const Duration(minutes: 30).inMilliseconds,
    );
  }

  /// ¿Hay algún gatito grande en [cuarto]? (A medianoche andan separados.)
  bool hayGatitos(Cuarto cuarto, [DateTime? ahora]) {
    final hora = ahora ?? DateTime.now();
    return dondeEstan(hora) == cuarto ||
        (escena(hora) == Escena.medianoche && dondeDuermen == cuarto);
  }

  /// Lo que se dibuja de [e] encima de los gatitos (y lo que comen).
  List<String> capasEscena(Escena e, int tick, DateTime ahora) {
    final f = tick % 4 < 2 ? 1 : 2;
    if (e.comida case final comida?) {
      return [
        e.capa(tick),
        Casita.asset(
          'plato_${platoDe(comida, ahora)?.dibujo ?? comida.dibujo}',
        ),
      ];
    }
    if (e == Escena.cocinando) {
      final quien = quienCocina(ahora);
      final comida = queCocinan(ahora);
      final pica = platoDe(comida, ahora)?.principal.name ?? comida.picando;
      return [
        Casita.asset('escena_cocinar_${quien}_$f'),
        Casita.asset('picando_${pica}_${otro(quien)}'),
      ];
    }
    return [e.capa(tick)];
  }

  /// ¿Hay tina para bañar a los gatitos? (en el baño)
  bool sePuedenBanar(Cuarto cuarto) =>
      cuarto == Cuarto.bano && puesto(Lugar.tina) != null;

  /// Las capas del cuarto, de atrás hacia adelante. Con [conMuebles] en
  /// false sale vacío (para mostrar un cuarto cerrado). [tick] avanza solo
  /// (unas tres veces por segundo) para que la casita se mueva: los
  /// gatitos parpadean y mueven la cola, y los visitantes se mueven. Con
  /// [banando] (y una tina puesta en el baño) los gatitos están en la tina.
  List<String> capas([
    Cuarto cuarto = Cuarto.sala,
    bool conMuebles = true,
    Momento momento = Momento.dia,
    int tick = 0,
    bool banando = false,
    DateTime? ahora,
    bool conGatitos = true,
    Cosa? comiendo,
    Receta? platoComiendo,
  ]) {
    final bebes = bebesEn(cuarto, ahora);
    // Lo que se ve por la ventana cambia con la hora.
    final cielo = ahora != null
        ? Cielo.de(ahora)
        : switch (momento) {
            Momento.dia => Cielo.dia,
            Momento.tarde => Cielo.atardecer,
            Momento.noche => Cielo.noche,
          };
    String dibujo(Cosa c) => switch (etapa(c, ahora)) {
      // Lo sembrado se ve chiquito hasta que crece.
      0 => Casita.asset('brote_${c.lugar!.name}'),
      1 => Casita.asset('planta_${c.lugar!.name}'),
      _ when c.lugar == Lugar.ventana && cielo != Cielo.dia => Casita.asset(
        '${c.id}_${cielo.name}',
      ),
      _ =>
        Casita.animadas.contains(c.id) && tick % 4 >= 2
            ? Casita.asset('${c.id}_2')
            : c.asset,
    };
    // Las escenas solo con la hora de verdad (sin [ahora] quedan quietos).
    final escena = conMuebles && ahora != null ? this.escena(ahora) : null;
    final enEsta = escena != null && cuartoDe(escena) == cuarto ? escena : null;
    // Con el botón de bañarlos, o en el bañito de la mañana.
    // Si les estás dando de comer, se despiertan y comen (ver [comiendo]).
    final comen = comiendo != null || platoComiendo != null;
    final enLaTina =
        !comen &&
        (banando || enEsta == Escena.bano) &&
        conMuebles &&
        sePuedenBanar(cuarto);
    final aqui = enLaTina || enEsta == Escena.siesta || comen ? null : enEsta;
    // A medianoche el blanco duerme solito.
    final soloBlanco =
        escena == Escena.medianoche &&
        cuarto != Cuarto.cocina &&
        dondeDuermen == cuarto;
    final duermen =
        !enLaTina &&
        !comen &&
        conMuebles &&
        (enEsta == Escena.siesta ||
            (aqui == null && (soloBlanco || this.duermen(cuarto, momento))));
    final cama = cuarto == Cuarto.sala ? 'camita' : 'cama';
    return [
      if (cuarto == Cuarto.terraza)
        Casita.asset(
          cielo == Cielo.dia ? 'cielo_terraza' : 'cielo_terraza_${cielo.name}',
        ),
      for (final l in cuarto.lugares)
        if (l.fijo)
          if (puesto(l) case final c?) dibujo(c),
      if (cuarto.base case final b?) Casita.asset(b),
      for (final l in cuarto.lugares)
        if (!l.fijo && conMuebles)
          // La comida solo se ve si hay una mesa donde ponerla.
          if (l != Lugar.comida || puesto(Lugar.mesa) != null)
            if (puesto(l) case final c?) dibujo(c),
      if (cuarto == Cuarto.sala && conMuebles && regalos.isNotEmpty)
        Casita.regaloEnvuelto,
      if (conMuebles && bebes.isNotEmpty && momento != Momento.noche)
        Casita.bebesAtras,
      if (!conGatitos)
        ...const <String>[]
      else if (enLaTina)
        Casita.asset('banando_${tick % 4 < 2 ? 1 : 2}')
      else if (duermen) ...[
        Casita.asset(soloBlanco ? 'dormido_blanco_$cama' : 'dormidos_$cama'),
        Casita.asset('zzz_${cama}_${tick % 6 < 3 ? 1 : 2}'),
      ] else ...[
        if (aqui == Escena.picnic) Casita.asset('escena_picnic_atras'),
        for (final g in [
          'naranja',
          if (aqui != Escena.medianoche) 'blanco',
        ]) ...[
          // Cada gatito mueve la cola a su ritmo y parpadea de vez en cuando.
          Casita.asset(
            (tick + (g == 'blanco' ? 3 : 0)) % 8 >= 6
                ? 'gatito_${g}_cola'
                : 'gatito_$g',
          ),
          if ((tick + (g == 'blanco' ? 7 : 0)) % 13 == 12)
            Casita.asset('parpadeo_$g'),
          for (final p in Parte.values)
            if (prenda(g, p) case final c?) c.assetRopa(g),
        ],
        if (aqui != null) ...capasEscena(aqui, tick, ahora!),
        if (comen) ...[
          Casita.asset('escena_comer_${tick % 4 < 2 ? 1 : 2}'),
          // La comida comprada, o el plato que cocinaron (uno por gatito).
          if (comiendo case final c?) c.assetDelante,
          if (platoComiendo case final r?) Casita.asset('plato_${r.dibujo}'),
        ],
      ],
      // Los bebés pasean (o duermen) encima del piso: ver [PaseoBebe].
      if (conMuebles && bebes.isNotEmpty)
        momento == Momento.noche ? Casita.bebesDurmiendo : Casita.bebesPaseando,
      if (momento != Momento.dia) Casita.asset(momento.name),
      // Las estrellas brillan encima de la noche.
      if (conGatitos && aqui == Escena.estrellas)
        Casita.asset('escena_estrellas_cielo_${tick % 4 < 2 ? 1 : 2}'),
      // El brillo de la tele en la penumbra.
      if (conGatitos && aqui == Escena.drama && momento != Momento.dia)
        Casita.asset('escena_drama_luz_${tick % 4 < 2 ? 1 : 2}'),
      if (momento == Momento.noche && conMuebles)
        for (final l in cuarto.lugares)
          if (puesto(l) case final c? when Casita.conLuz.contains(c.id))
            Casita.asset('luz_${c.id}'),
      Casita.asset(cuarto.marco),
    ];
  }
}

/// Un regalo sorpresa: lo compra uno "para el otro" con un mensajito. Le
/// aparece envuelto en la casita hasta que lo abre.
class Regalo {
  const Regalo({required this.de, this.mensaje = '', this.gatito});

  /// uid de quien lo regaló.
  final String de;
  final String mensaje;

  /// Si es ropita: a qué gatito se la ponen al abrirlo.
  final String? gatito;

  factory Regalo.fromMap(Map<String, dynamic> d) => Regalo(
    de: d['de'] as String? ?? '',
    mensaje: d['mensaje'] as String? ?? '',
    gatito: d['gatito'] as String?,
  );

  Map<String, Object> toMap() => {
    'de': de,
    'mensaje': mensaje,
    'gatito': ?gatito,
  };
}

/// Una compra grande que propone uno y aprueba el otro.
class Propuesta {
  const Propuesta({
    required this.id,
    required this.cosa,
    required this.de,
    this.gatito,
  });

  /// Único para cada propuesta (para no repetir el aviso).
  final String id;

  /// Id de la [Cosa].
  final String cosa;

  /// uid de quien la propuso.
  final String de;

  /// Si es ropita: a qué gatito se le pone.
  final String? gatito;

  Cosa? get queCosa => Catalogo.porId(cosa);

  factory Propuesta.fromMap(Map<String, dynamic> d) => Propuesta(
    id: d['id'] as String? ?? '',
    cosa: d['cosa'] as String? ?? '',
    de: d['de'] as String? ?? '',
    gatito: d['gatito'] as String?,
  );

  Map<String, Object> toMap() => {
    'id': id,
    'cosa': cosa,
    'de': de,
    'gatito': ?gatito,
  };
}

/// Un movimiento del monedero: `couples/{id}/casitaMovs/{id}`.
///
/// El id dice de dónde salió, para que nada dé pescaditos dos veces:
/// `pregunta_{día}_{uid}`, `animo_{día}_{uid}`, `respira_{día}_{uid}`,
/// `pomodoro_{logro}`, `juego_{día}_{uid}_{1..3}`,
/// `racha{meta}_{inicio}`, `compra_{cosa}`, `carta_{carta}` y
/// `reparto_{lunes}`.
class Movimiento {
  const Movimiento({
    required this.id,
    required this.tipo,
    required this.uid,
    required this.cantidad,
    this.ref,
    this.cuando,
  });

  static const pregunta = 'pregunta';
  static const animo = 'animo';
  static const respira = 'respira';
  static const juego = 'juego';
  static const dibujo = 'dibujo';
  static const memorama = 'memorama';
  static const rompecabezas = 'rompe';
  static const sudoku = 'sudoku';
  static const telefono = 'telefono';
  static const palabra = 'palabra';
  static const verdades = 'verdades';
  static const rapido = 'rapido';
  static const cuatro = 'cuatro';
  static const escondidas = 'escondidas';
  static const rachaJuegos = 'rachajuegos';
  static const pomodoro = 'pomodoro';
  static const racha = 'racha';
  static const compra = 'compra';
  static const carta = 'carta';
  static const reparto = 'reparto';
  static const mercado = 'mercado';
  static const antojo = 'antojo';
  static const coleccion = 'coleccion';

  final String id;
  final String tipo;
  final String uid;

  /// Positivo si se ganó, negativo si se gastó.
  final int cantidad;

  /// El día, el logro o la cosa comprada.
  final String? ref;
  final DateTime? cuando;

  factory Movimiento.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const {};
    return Movimiento(
      id: d.id,
      tipo: m['tipo'] as String? ?? '',
      uid: m['uid'] as String? ?? '',
      cantidad: (m['cantidad'] as num?)?.toInt() ?? 0,
      ref: m['ref'] as String?,
      cuando: (m['creadoEn'] as Timestamp?)?.toDate(),
    );
  }

  /// "respondió la pregunta del día", "compró Sofá azul"…
  String get que => switch (tipo) {
    pregunta => 'respondió la pregunta del día',
    animo => 'contó cómo se siente',
    respira => 'respiró con los gatitos',
    juego => 'jugó un juego de pareja',
    dibujo => 'jugó a dibujar y adivinar',
    memorama => 'terminó un memorama',
    rompecabezas => 'armó un rompecabezas',
    sudoku => 'completó un sudoku',
    telefono => 'jugó al teléfono descompuesto',
    palabra => 'jugó la palabra del día',
    verdades => 'jugó a dos verdades y una mentira',
    rapido => 'jugó a responde rápido',
    cuatro => 'jugó a cuatro en línea',
    escondidas => 'jugó a las escondidas',
    rachaJuegos => 'jugaron juntos varios días seguidos (bonus)',
    pomodoro => 'completó un pomodoro',
    racha => 'llegó a una racha nueva (bonus)',
    compra => switch (Catalogo.porId(ref)) {
      final c? when c.esCuarto => 'abrió ${_el(c.cuarto!)}',
      final c? when c.esBebe => 'adoptó al ${c.nombre.toLowerCase()}',
      final c? => 'compró ${c.nombre}',
      null => 'compró algo',
    },
    carta => 'mandó una carta sorpresa',
    reparto => 'le pagó al repartidor la caja de la semana',
    mercado => switch (Ingrediente.values.asNameMap()[ref]) {
      final i? => 'compró ${i.uno} en el mercadito',
      null => 'compró algo en el mercadito',
    },
    antojo => 'cumplieron un antojo cocinando juntos (bonus)',
    coleccion => switch (Coleccion.deNombre(ref)) {
      final c? => 'completaron la colección «${c.nombre}»',
      null => 'completaron una colección',
    },
    _ => '',
  };
}

String _el(Cuarto c) =>
    c == Cuarto.cocina ? 'la cocina' : 'el ${c.nombre.toLowerCase()}';

/// Algo que se acaba de ganar (para el aviso "+10").
class Ganancia {
  const Ganancia(this.cantidad, this.motivo);
  final int cantidad;
  final String motivo;
}

/// Por dónde anda un gatito bebé en cada paso de la animación.
///
/// Los bebés caminan por una vuelta alrededor de donde se sientan los
/// gatitos grandes (atrás, a los lados y adelante), así nunca se les suben
/// encima. Cada bebé tiene su pedacito de la vuelta, así tampoco se
/// enciman entre ellos. Va a un punto elegido "al azar" (siempre el mismo
/// para el mismo paso, así no hace falta guardar nada), descansa un ratito
/// y sigue. De noche duermen en fila, adelante.
class PaseoBebe {
  const PaseoBebe(this.x, this.y, {this.paso = 0, this.izquierda = false});

  /// Esquina de arriba a la izquierda del sprite, en píxeles del cuarto.
  final double x, y;

  /// 0 parado, 1 o 2 caminando (cuadro a o b).
  final int paso;

  /// Mira a la izquierda (se dibuja al revés).
  final bool izquierda;

  bool get caminando => paso != 0;

  /// En la fila de atrás (detrás de los gatitos grandes).
  bool get atras => y < _abajo;

  static const ancho = 10.0;
  static const alto = 9.0;

  /// La vuelta: de [_izq] a [_der] y de [_arriba] a [_abajo] (esquina del
  /// sprite). Los gatitos grandes ocupan x 20–62, y 70–90.
  static const _izq = 3.0, _der = 68.0, _arriba = 60.0, _abajo = 91.0;
  static const _largoX = _der - _izq, _largoY = _abajo - _arriba;
  static const largo = 2 * (_largoX + _largoY);

  /// Pasos de cada tramo: camina [_camina] y descansa el resto.
  static const _tramo = 14;
  static const _camina = 9;

  static int _mezcla(int i, int k, int sal) {
    var h = (i + 1) * 73856093 ^ (k + 7) * 19349663 ^ sal * 83492791;
    h = (h ^ (h >> 13)) * 1274126177;
    return (h ^ (h >> 16)) & 0x7fffffff;
  }

  /// Punto de la vuelta a la distancia [s] (contando desde arriba a la
  /// izquierda, en el sentido del reloj).
  static (double, double) _enLaVuelta(double s) {
    s %= largo;
    if (s < _largoX) return (_izq + s, _arriba);
    s -= _largoX;
    if (s < _largoY) return (_der, _arriba + s);
    s -= _largoY;
    if (s < _largoX) return (_der - s, _abajo);
    s -= _largoX;
    return (_izq, _abajo - s);
  }

  /// Dónde quiere ir el bebé [i] de [total] en el tramo [k]: dentro de su
  /// pedacito de la vuelta, dejando lugar para el sprite.
  static double _meta(int i, int total, int k) {
    final pedazo = largo / total;
    // 20 de separación entre pedacitos: alcanza aunque queden a los dos
    // lados de una esquina.
    final libre = math.max(0.0, pedazo - 20);
    return i * pedazo + (_mezcla(i, k, 1) % 1000) / 1000 * libre;
  }

  static PaseoBebe en(int i, int tick, {int total = 1}) {
    total = math.max(total, i + 1);
    final t = tick + i * 5;
    final k = t ~/ _tramo;
    final f = t % _tramo;
    final s0 = _meta(i, total, k);
    final s1 = _meta(i, total, k + 1);
    final s = f >= _camina ? s1 : s0 + (s1 - s0) * f / _camina;
    final (x, y) = _enLaVuelta(s);
    // Hacia dónde mira: según hacia dónde avanza en la vuelta.
    final (xa, _) = _enLaVuelta(s0 + (s1 - s0) * math.max(0, f - 1) / _camina);
    final (xb, _) = _enLaVuelta(
      s0 + (s1 - s0) * math.min(_camina, f + 1) / _camina,
    );
    return PaseoBebe(
      x,
      y,
      paso: f >= _camina ? 0 : (f.isEven ? 1 : 2),
      izquierda: xb < xa || (xb == xa && s1 < s0 && y >= _abajo),
    );
  }

  /// Donde duerme el bebé [i] (en fila, adelante).
  static PaseoBebe durmiendo(int i) => PaseoBebe(_izq + (i % 6) * 12.5, _abajo);
}

/// Algo en la olla: uno de los dos empezó a cocinar [receta] y falta que el
/// otro le ayude picando para que salga (`casita/estado.cocinando`).
/// Un antojo: uno le pide a la pareja un plato ("se me antoja sopa de
/// tomate"). Si lo cocinan juntos, ganan [bonus] pescaditos extra.
class Antojo {
  const Antojo({
    required this.id,
    required this.receta,
    required this.de,
    required this.en,
  });

  /// Los pescaditos extra al cumplirlo.
  static const bonus = 15;

  final String id;
  final Receta receta;

  /// uid de quien tiene el antojo.
  final String de;

  /// Cuándo lo pidió (milisegundos).
  final int en;

  Map<String, Object> datos() => {
    'id': id,
    'receta': receta.name,
    'nombre': receta.nombre,
    'de': de,
    'en': en,
  };

  static Antojo? fromMap(Object? m) => switch (m) {
    {
      'id': final String id,
      'receta': final String r,
      'de': final String de,
      'en': final num en,
    }
        when Receta.values.asNameMap()[r] != null =>
      Antojo(id: id, receta: Receta.values.byName(r), de: de, en: en.toInt()),
    _ => null,
  };
}

class Olla {
  const Olla({
    required this.id,
    required this.receta,
    required this.de,
    required this.en,
  });

  /// Cuánto espera la olla a que la pareja ayude.
  static const espera = Duration(days: 1);

  final String id;
  final Receta receta;

  /// uid de quien la puso a cocinar.
  final String de;

  /// Cuándo (milisegundos).
  final int en;

  static Olla? fromMap(Object? m) => switch (m) {
    {
      'id': final String id,
      'receta': final String r,
      'de': final String de,
      'en': final num en,
    }
        when Receta.values.asNameMap()[r] != null =>
      Olla(id: id, receta: Receta.values.byName(r), de: de, en: en.toInt()),
    _ => null,
  };
}

/// Una receta del libro: cuántas veces la cocinaron y cuándo.
class EntradaLibro {
  const EntradaLibro({
    required this.veces,
    required this.primera,
    required this.ultima,
  });

  final int veces;
  final DateTime primera;
  final DateTime ultima;

  static EntradaLibro? fromMap(Object? m) => switch (m) {
    {'veces': final num v, 'primera': final num p, 'ultima': final num u} =>
      EntradaLibro(
        veces: v.toInt(),
        primera: DateTime.fromMillisecondsSinceEpoch(p.toInt()),
        ultima: DateTime.fromMillisecondsSinceEpoch(u.toInt()),
      ),
    _ => null,
  };
}

/// El pan desde cero (`casita/estado.pan`): uno lo amasa, la masa crece
/// unas horas y después cualquiera de los dos lo hornea.
class PanCasero {
  const PanCasero({required this.de, required this.en});

  /// Cuánto tarda en crecer la masa.
  static const crece = Duration(hours: 3);

  /// uid de quien lo amasó.
  final String de;

  /// Cuándo lo amasó (milisegundos).
  final int en;

  DateTime get amasado => DateTime.fromMillisecondsSinceEpoch(en);
  DateTime get creceEn => amasado.add(crece);

  /// ¿Ya creció la masa?
  bool listo(DateTime ahora) => !ahora.isBefore(creceEn);

  /// Cuánto falta para que crezca (cero si ya creció).
  Duration falta(DateTime ahora) =>
      listo(ahora) ? Duration.zero : creceEn.difference(ahora);

  /// "2 h 10 min", "25 min", "menos de un minuto".
  static String texto(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    if (h == 0 && m == 0) return 'menos de un minuto';
    if (h == 0) return '$m min';
    if (m == 0) return '$h h';
    return '$h h $m min';
  }

  static PanCasero? fromMap(Object? m) => switch (m) {
    {'de': final String de, 'en': final num en} => PanCasero(
      de: de,
      en: en.toInt(),
    ),
    _ => null,
  };
}

/// La maceta de la casita (`casita/estado.maceta`): cada uno la riega una
/// vez por semana; cuando la regaron los dos, crece un poquito.
class Maceta {
  const Maceta({this.etapa = 0, this.semana, this.regaron = const []});

  static const nueva = Maceta();

  /// Cuántas veces creció (0 = tierra con semilla). Desde [conFlor] ya
  /// tiene flor, y cada semana más le sale otra.
  final int etapa;

  /// La semana (lunes "yyyy-MM-dd") de [regaron].
  final String? semana;

  /// Quiénes la regaron esa semana (uids).
  final List<String> regaron;

  static const conFlor = 4;

  static const nombres = [
    'Una semillita',
    'Un brote',
    'Unas hojitas',
    'Una plantita',
    'Una flor',
  ];

  /// "Una flor", "3 flores"…
  String get nombre {
    if (etapa < conFlor) return nombres[etapa];
    final flores = etapa - conFlor + 1;
    return flores == 1 ? 'Una flor' : '$flores flores';
  }

  /// Quiénes ya la regaron en la semana de [hoy].
  List<String> regaronEn(DateTime hoy) =>
      semana == Repartidor.semana(hoy) ? regaron : const [];

  /// ¿[uid] ya la regó esta semana?
  bool yaRego(String uid, DateTime hoy) => regaronEn(hoy).contains(uid);

  /// La maceta después de que [uid] la riega [hoy]. Crece cuando la
  /// regaron todos los de [miembros] esa semana (uno solo si no tienen
  /// pareja). Null si ya la había regado esta semana.
  Maceta? regar(String uid, DateTime hoy, List<String> miembros) {
    if (yaRego(uid, hoy)) return null;
    final antes = regaronEn(hoy);
    final ahora = [...antes, uid];
    bool todos(List<String> r) =>
        (miembros.isEmpty ? [uid] : miembros).every(r.contains);
    return Maceta(
      etapa: !todos(antes) && todos(ahora) ? etapa + 1 : etapa,
      semana: Repartidor.semana(hoy),
      regaron: ahora,
    );
  }

  Map<String, Object> datos() => {
    'etapa': etapa,
    'semana': ?semana,
    'regaron': regaron,
  };

  static Maceta fromMap(Object? m) => switch (m) {
    {'etapa': final num e} => Maceta(
      etapa: e.toInt().clamp(0, 999),
      semana: m['semana'] as String?,
      regaron: [
        for (final u in (m['regaron'] as List?) ?? const []) ?u as String?,
      ],
    ),
    _ => nueva,
  };
}

/// Una notita pegada en el refri de la cocina (`casita/estado.refri`).
class NotitaRefri {
  const NotitaRefri({
    required this.id,
    required this.de,
    required this.texto,
    required this.en,
  });

  /// Cuántas caben en el refri (al pegar otra se cae la más vieja).
  static const caben = 6;

  /// Lo más largo que puede ser una notita.
  static const largo = 80;

  final String id;

  /// uid de quien la pegó.
  final String de;
  final String texto;

  /// Cuándo la pegó (milisegundos).
  final int en;

  Map<String, Object> datos() => {'id': id, 'de': de, 'texto': texto, 'en': en};

  static NotitaRefri? fromMap(Object? m) => switch (m) {
    {
      'id': final String id,
      'de': final String de,
      'texto': final String texto,
      'en': final num en,
    } =>
      NotitaRefri(id: id, de: de, texto: texto, en: en.toInt()),
    _ => null,
  };

  /// El refri después de pegar [nueva]: va al final y, si ya no caben, se
  /// cae la más vieja.
  static List<NotitaRefri> pegar(List<NotitaRefri> refri, NotitaRefri nueva) {
    final todas = [...refri, nueva];
    return todas.length > caben ? todas.sublist(todas.length - caben) : todas;
  }
}

/// A quién se le da de comer: los pececitos de la pecera o el pajarito.
enum Mascota {
  pecera(Lugar.pecera, 'los pececitos', '🐠', [
    'Pececito bebé',
    'Pececito juguetón',
    'Pez grandecito',
    'Pez gigante',
    'Rey de la pecera',
  ]),
  pajarito(Lugar.pajarito, 'el pajarito', '🐦', [
    'Pajarito tímido',
    'Pajarito que pía',
    'Pajarito cantor',
    'Pajarito tenor',
    'Estrella del canto',
  ]);

  const Mascota(this.lugar, this.quienes, this.emoji, this.niveles);

  final Lugar lugar;

  /// "los pececitos", "el pajarito".
  final String quienes;
  final String emoji;

  /// Cómo se llama según cuántos días le dieron de comer ([dias]).
  final List<String> niveles;

  /// Cuántos días de comida hacen falta para cada nivel.
  static const dias = [0, 3, 7, 15, 30];

  static Mascota? deNombre(String? n) => values.asNameMap()[n];
}

/// Cuánto le dieron de comer a una [Mascota] (`casita/estado.mascotas`).
class Comidita {
  const Comidita({this.dia, this.dias = 0, this.racha = 0, this.por});

  static const nada = Comidita();

  /// El último día que comió ("yyyy-MM-dd", del celular de quien le dio).
  final String? dia;

  /// Cuántos días comió en total.
  final int dias;

  /// Cuántos días seguidos.
  final int racha;

  /// uid de quien le dio de comer la última vez.
  final String? por;

  static String diaDe(DateTime t) =>
      '${t.year.toString().padLeft(4, '0')}-'
      '${t.month.toString().padLeft(2, '0')}-'
      '${t.day.toString().padLeft(2, '0')}';

  bool comioHoy(DateTime hoy) => dia == diaDe(hoy);

  /// El nivel (0 a 4) según [dias].
  int get nivel {
    var n = 0;
    for (var i = 0; i < Mascota.dias.length; i++) {
      if (dias >= Mascota.dias[i]) n = i;
    }
    return n;
  }

  /// Cuántos días faltan para el siguiente nivel (null si ya es el último).
  int? get faltan =>
      nivel + 1 < Mascota.dias.length ? Mascota.dias[nivel + 1] - dias : null;

  /// Después de que [uid] le da de comer [hoy] (null si ya comió hoy).
  Comidita? darDeComer(String uid, DateTime hoy) {
    if (comioHoy(hoy)) return null;
    final ayer = diaDe(DateTime(hoy.year, hoy.month, hoy.day - 1));
    return Comidita(
      dia: diaDe(hoy),
      dias: dias + 1,
      racha: dia == ayer ? racha + 1 : 1,
      por: uid,
    );
  }

  Map<String, Object> datos() => {
    'dia': ?dia,
    'dias': dias,
    'racha': racha,
    'por': ?por,
  };

  static Comidita fromMap(Object? m) => switch (m) {
    {'dias': final num d} => Comidita(
      dia: m['dia'] as String?,
      dias: d.toInt(),
      racha: (m['racha'] as num?)?.toInt() ?? 0,
      por: m['por'] as String?,
    ),
    _ => nada,
  };
}

/// Un grupo de cosas de la tienda: si las juntan todas, ganan
/// [premio] pescaditos (una sola vez). Las mismas listas están en
/// `firestore.rules` (`colecciones()`): si cambian aquí, cambian allá.
enum Coleccion {
  pajaritos('Los tres pajaritos', [
    'pajarito_azul',
    'pajarito_canario',
    'pajarito_rosa',
  ]),
  peceras('Todas las peceras', [
    'pecera_pececito',
    'pecera_pareja',
    'pecera_koi',
  ]),
  banda('La banda de los gatitos', ['piano', 'bateria', 'arpa']),
  lentes('Colección de lentes', [
    'lentes',
    'lentes_sol',
    'lentes_redondos',
    'lentes_corazon',
    'lentes_estrella',
    'lentes_pasta',
  ]),
  bosquecito('Bosquecito', [
    'arbol_manzano',
    'arbol_cerezo',
    'arbol_naranjo',
    'arbol_limonero',
    'arbol_durazno',
  ]),
  estanques('Todos los estanques', [
    'estanque_peces',
    'estanque_fuente',
    'estanque_koi',
    'estanque_koi_loto',
  ]),
  pijamada('Pijamada', [
    'pijama_estrellas',
    'pijama_rayas',
    'pijama_corazones',
    'pijama_dino',
  ]),
  plantitas('Jardín de interior', [
    'planta_cactus',
    'planta_monstera',
    'planta_suculentas',
    'planta_helecho',
    'planta_bonsai',
    'planta_girasol',
  ]),
  juguetes('Caja de juguetes', [
    'ratoncitos',
    'cubos',
    'patito_hule',
    'balde_juguetes',
    'movil_estrellas',
  ]),
  estrellas('Noche de estrellas', [
    'telescopio',
    'puf_estrellas',
    'farolitos_papel',
    'cuarto_terraza',
  ]);

  const Coleccion(this.nombre, this.cosas);

  final String nombre;
  final List<String> cosas;

  /// Los pescaditos al completarla.
  static const premio = 40;

  /// El movimiento con que cobran el premio (uno por colección).
  String get movId => 'coleccion_$name';

  int cuantasTienen(Set<String> tenemos) =>
      cosas.where(tenemos.contains).length;

  bool completa(Set<String> tenemos) => tenemos.containsAll(cosas);

  static Coleccion? deNombre(String? n) => values.asNameMap()[n];
}

/// Un premio de la repisa: no se compra, se gana con lo que hacen juntos.
class Premio {
  const Premio(this.id, this.nombre, this.como, this.tienen, this.meta);

  final String id;
  final String nombre;

  /// "Cocinen 50 veces".
  final String como;

  /// Cuánto llevan y cuánto hace falta.
  final int tienen;
  final int meta;

  bool get ganado => tienen >= meta;

  /// Todos los premios, con lo que llevan. [diasJuntos] es null si no
  /// saben desde cuándo están juntos.
  static List<Premio> de(EstadoCasita e, {int? diasJuntos}) {
    final veces = e.libro.values.fold<int>(0, (a, l) => a + l.veces);
    final cuartos = Cuarto.values.where(e.abierto).length;
    final comidas = [for (final m in Mascota.values) e.comidita(m).dias]
        .fold<int>(0, math.max);
    final completas = Coleccion.values
        .where((c) => c.completa(e.tenemos))
        .length;
    return [
      Premio(
        'primera_receta',
        'Primera receta',
        'Cocinen juntos una vez',
        veces,
        1,
      ),
      Premio(
        'recetas_10',
        'Chefs en pareja',
        'Cocinen 10 recetas distintas',
        e.libro.length,
        10,
      ),
      Premio(
        'cocina_50',
        'Medalla de la cocina',
        'Cocinen 50 veces',
        veces,
        50,
      ),
      Premio(
        'cosas_50',
        'Casita llena',
        'Tengan 50 cosas en la casita',
        e.tenemos.length,
        50,
      ),
      Premio(
        'cosas_150',
        'Casita de ensueño',
        'Tengan 150 cosas en la casita',
        e.tenemos.length,
        150,
      ),
      Premio(
        'cuartos',
        'Toda la casa',
        'Abran todos los cuartos',
        cuartos,
        Cuarto.values.length,
      ),
      Premio(
        'bebe',
        'Familia que crece',
        'Adopten un gatito bebé',
        e.bebes.length,
        1,
      ),
      Premio(
        'maceta',
        'Mano verde',
        'Hagan florecer la maceta',
        e.maceta.etapa,
        Maceta.conFlor,
      ),
      Premio(
        'mascotas',
        'Cuidadores',
        'Denle de comer 30 días a la pecera o '
            'al pajarito',
        comidas,
        30,
      ),
      Premio(
        'coleccion',
        'Coleccionistas',
        'Completen una colección',
        completas,
        1,
      ),
      if (diasJuntos != null) ...[
        Premio(
          'dias_100',
          '100 días juntos',
          'Lleguen a 100 días juntos',
          diasJuntos,
          100,
        ),
        Premio(
          'aniversario',
          'Un año juntos',
          'Lleguen a su primer año',
          diasJuntos,
          365,
        ),
      ],
    ];
  }
}
