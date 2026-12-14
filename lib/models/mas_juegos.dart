import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';

Map<String, Object?> _cobros(Map<String, dynamic> m) =>
    Map<String, Object?>.of((m['cobros'] as Map?)?.cast() ?? const {});

// ---------------------------------------------------------------------------
// Responde rápido
// ---------------------------------------------------------------------------

/// Responde rápido (`couples/{c}/rapido/{id}`): salen 5 categorías y cada
/// uno escribe lo primero que se le ocurre, con 10 segundos por categoría.
/// Ganan puntos cuando escribieron lo mismo.
class Rapido {
  const Rapido({
    required this.id,
    required this.por,
    required this.categorias,
    this.respuestas = const {},
    this.estado = 'jugando',
    this.creadaEn,
    this.cobros = const {},
  });

  static const rondas = 5;
  static const segundos = 10;
  static const maxRespuesta = 40;

  final String id;

  /// Quién la empezó.
  final String por;

  /// Índices de [categoriasTodas].
  final List<int> categorias;

  /// Lo que escribió cada uno (5 respuestas, "" si no alcanzó).
  final Map<String, List<String>> respuestas;

  /// 'jugando' o 'terminada' (cuando respondieron los dos).
  final String estado;
  final DateTime? creadaEn;
  final Map<String, Object?> cobros;

  bool get terminada => estado == 'terminada';
  bool respondio(String uid) => respuestas.containsKey(uid);
  bool puedeCobrar(String uid) => terminada && !cobros.containsKey(uid);

  String categoria(int i) => categoriasTodas[categorias[i]];

  /// En qué rondas coincidieron (las dos respuestas iguales y no vacías).
  List<bool> coincidencias() {
    final l = respuestas.values.toList();
    if (l.length < 2) return List.filled(rondas, false);
    return [
      for (var i = 0; i < rondas; i++)
        iguales(l[0].elementAtOrNull(i) ?? '', l[1].elementAtOrNull(i) ?? ''),
    ];
  }

  int get puntos => coincidencias().where((c) => c).length;

  /// Pone en minúsculas, sin tildes, sin artículos al principio y sin la
  /// "s" del plural, para que "Los gatos" y "gato" cuenten igual.
  static String normalizar(String s) {
    const tildes = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u'};
    var t = s.toLowerCase().trim();
    t = [for (final c in t.split('')) tildes[c] ?? c].join();
    t = t.replaceAll(RegExp(r'[^a-zñ0-9 ]'), ' ');
    final palabras = [
      for (final p in t.split(' '))
        if (p.isNotEmpty) p,
    ];
    const articulos = {'el', 'la', 'los', 'las', 'un', 'una', 'unos', 'unas'};
    while (palabras.length > 1 && articulos.contains(palabras.first)) {
      palabras.removeAt(0);
    }
    return [
      for (final p in palabras)
        p.length > 3 && p.endsWith('es') && !p.endsWith('ses')
            ? p.substring(0, p.length - 2)
            : p.length > 3 && p.endsWith('s')
            ? p.substring(0, p.length - 1)
            : p,
    ].join(' ');
  }

  static bool iguales(String a, String b) {
    final x = normalizar(a), y = normalizar(b);
    return x.isNotEmpty && x == y;
  }

  /// 5 categorías distintas al azar, evitando las de [recientes] si se
  /// puede.
  static List<int> elegir([
    math.Random? r,
    Iterable<int> recientes = const [],
  ]) {
    r ??= math.Random();
    final evitar = recientes.toSet();
    final nuevas = [
      for (var i = 0; i < categoriasTodas.length; i++)
        if (!evitar.contains(i)) i,
    ]..shuffle(r);
    final viejas = [...evitar.where((i) => i < categoriasTodas.length)]
      ..shuffle(r);
    return [...nuevas, ...viejas].take(rondas).toList();
  }

  static Rapido? fromDoc(DocumentSnapshot<Map<String, dynamic>> d) =>
      fromMap(d.id, d.data());

  static Rapido? fromMap(String id, Map<String, dynamic>? m) => switch (m) {
    {'por': final String por, 'categorias': final List c}
        when c.length == rondas &&
            c.every((x) => x is num && x >= 0 && x < categoriasTodas.length) =>
      Rapido(
        id: id,
        por: por,
        categorias: [for (final x in c) (x as num).toInt()],
        respuestas: {
          for (final e in ((m['respuestas'] as Map?) ?? const {}).entries)
            if (e.key is String && e.value is List)
              e.key as String: [
                for (final x in e.value as List) x is String ? x : '',
              ],
        },
        estado: (m['estado'] as String?) ?? 'jugando',
        creadaEn: (m['creadaEn'] as Timestamp?)?.toDate(),
        cobros: _cobros(m),
      ),
    _ => null,
  };

  /// Las categorías. Solo se agregan al final (las partidas guardan el
  /// número de cada una).
  static const categoriasTodas = [
    'Una fruta roja',
    'Algo que hay en nuestra casita',
    'Un nombre para un gatito',
    'Algo que se come en el desayuno',
    'Un lugar al que iríamos de viaje',
    'Algo que llevas en la mochila',
    'Un color que te gusta',
    'Una comida para un día de lluvia',
    'Un animal que vive en el mar',
    'Algo que hacemos en una videollamada',
    'Una palabra para decir "te quiero"',
    'Un postre',
    'Algo que se pone en la cabeza',
    'Una película de dibujos animados',
    'Un regalo bonito',
    'Algo amarillo',
    'Un deporte',
    'Algo que hay en la cocina',
    'Un sabor de helado',
    'Algo que hace un gatito',
    'Una bebida caliente',
    'Un instrumento musical',
    'Algo que se hace un domingo',
    'Un insecto',
    'Una flor',
    'Algo que hay en la playa',
    'Una verdura',
    'Un apodo cariñoso',
    'Algo que da miedo',
    'Una fiesta del año',
    'Algo que se lleva a un picnic',
    'Un juego de mesa',
    'Algo azul',
    'Un animal de granja',
    'Algo que se hace antes de dormir',
    'Un país',
    'Una comida que se come con las manos',
    'Algo suave',
    'Un superhéroe',
    'Algo que hay en el cielo',
    'Una prenda de invierno',
    'Algo que se compra en el mercado',
    'Una canción para cantar juntos',
    'Algo que se guarda en el refri',
    'Un oficio o profesión',
    'Algo que brilla',
    'Una fruta tropical',
    'Un animal con rayas',
    'Algo que se hace en una cita',
    'Una cosa del baño',
    'Un pan',
    'Algo que se hace cuando llueve',
    'Un dulce de cumpleaños',
    'Algo redondo',
    'Un ave',
    'Una comida china',
    'Algo que hay en un parque',
    'Un lugar de la ciudad',
    'Algo que se usa para escribir',
    'Una estación del año',
    'Algo que se ve en el zoológico',
    'Una comida picante',
    'Algo que tiene ruedas',
    'Un juguete',
    'Algo verde',
    'Algo que se pone en una ensalada',
    'Una emoción',
    'Algo que se hace al despertar',
    'Algo que hay en un dormitorio',
    'Un relleno de empanada',
    'Algo dulce que no es postre',
    'Algo que se lleva a la playa',
    'Un número de la suerte',
    'Algo que hay en una fiesta',
    'Un animal pequeñito',
    'Algo que huele rico',
    'Algo que se hace en vacaciones',
    'Un personaje de cuento',
    'Algo frío',
    'Una cosa que se pierde siempre',
    'Un ingrediente de la pizza',
    'Algo que hay en una tienda',
    'Una parte del cuerpo',
    'Algo que se hace con amigos',
    'Algo que se toma en un vaso',
    'Algo que hay en un jardín',
    'Una forma de ir al trabajo',
    'Un planeta',
    'Algo que se regala en San Valentín',
    'Algo que hay en la escuela',
    'Una cosa que se hornea',
    'Algo naranja',
    'Un animal de la selva',
    'Algo que se hace en la mañana',
    'Una comida para compartir',
    'Algo que se dobla',
    'Una app del celular',
    'Algo que se pinta',
    'Una sopa',
    'Algo que hace ruido',
  ];
}

// ---------------------------------------------------------------------------
// Cuatro en línea
// ---------------------------------------------------------------------------

/// Cuatro en línea (`couples/{c}/cuatro/{id}`): por turnos, cada uno suelta
/// una ficha en una columna. Gana quien junta 4 seguidas.
class Cuatro {
  const Cuatro({
    required this.id,
    required this.por,
    this.jugadas = const [],
    this.estado = 'jugando',
    this.ganador,
    this.creadaEn,
    this.cobros = const {},
  });

  static const columnas = 7;
  static const filas = 6;

  final String id;

  /// Quién empezó: juega con el gatito naranja y mueve en los turnos pares.
  final String por;

  /// La columna de cada jugada, en orden.
  final List<int> jugadas;

  /// 'jugando' o 'terminada'.
  final String estado;

  /// uid de quien ganó; null si quedó en empate (o si sigue).
  final String? ganador;
  final DateTime? creadaEn;
  final Map<String, Object?> cobros;

  bool get terminada => estado == 'terminada';
  bool puedeCobrar(String uid) => terminada && !cobros.containsKey(uid);

  /// ¿Le toca a [uid]?
  bool teToca(String uid) =>
      !terminada && (jugadas.length.isEven == (uid == por));

  /// Cuántas fichas hay en cada columna.
  List<int> get alturas {
    final a = List.filled(columnas, 0);
    for (final c in jugadas) {
      a[c]++;
    }
    return a;
  }

  bool cabe(int col) => col >= 0 && col < columnas && alturas[col] < filas;

  /// El tablero: [fila][columna], fila 0 abajo. 0 vacío, 1 quien empezó,
  /// 2 la pareja.
  static List<List<int>> tableroDe(List<int> jugadas) {
    final t = List.generate(filas, (_) => List.filled(columnas, 0));
    final a = List.filled(columnas, 0);
    for (var i = 0; i < jugadas.length; i++) {
      final c = jugadas[i];
      if (a[c] >= filas) continue;
      t[a[c]][c] = i.isEven ? 1 : 2;
      a[c]++;
    }
    return t;
  }

  List<List<int>> get tablero => tableroDe(jugadas);

  /// Las 4 (o más) casillas en línea de [ficha], o null.
  static List<(int, int)>? linea(List<List<int>> t, int ficha) {
    const dirs = [(0, 1), (1, 0), (1, 1), (1, -1)];
    for (var f = 0; f < filas; f++) {
      for (var c = 0; c < columnas; c++) {
        if (t[f][c] != ficha) continue;
        for (final (df, dc) in dirs) {
          final l = <(int, int)>[];
          var ff = f, cc = c;
          while (ff >= 0 &&
              ff < filas &&
              cc >= 0 &&
              cc < columnas &&
              t[ff][cc] == ficha) {
            l.add((ff, cc));
            ff += df;
            cc += dc;
          }
          if (l.length >= 4) return l;
        }
      }
    }
    return null;
  }

  /// La línea ganadora, si hay.
  List<(int, int)>? get ganadora {
    final t = tablero;
    return linea(t, 1) ?? linea(t, 2);
  }

  /// Cómo queda después de que [uid] suelta su ficha en [col]:
  /// (jugadas, terminada, ganador).
  (List<int>, bool, String?) jugar(String uid, int col) {
    final nuevas = [...jugadas, col];
    final ficha = nuevas.length.isOdd ? 1 : 2;
    final gano = linea(tableroDe(nuevas), ficha) != null;
    final lleno = nuevas.length >= columnas * filas;
    return (nuevas, gano || lleno, gano ? uid : null);
  }

  /// (victorias de [yo], victorias de la pareja, empates).
  static (int, int, int) marcador(Iterable<Cuatro> partidas, String yo) {
    var mias = 0, suyas = 0, empates = 0;
    for (final p in partidas) {
      if (!p.terminada) continue;
      if (p.ganador == null) {
        empates++;
      } else if (p.ganador == yo) {
        mias++;
      } else {
        suyas++;
      }
    }
    return (mias, suyas, empates);
  }

  static Cuatro? fromDoc(DocumentSnapshot<Map<String, dynamic>> d) =>
      fromMap(d.id, d.data());

  static Cuatro? fromMap(String id, Map<String, dynamic>? m) => switch (m) {
    {'por': final String por, 'jugadas': final List j}
        when j.every((x) => x is num && x >= 0 && x < columnas) =>
      Cuatro(
        id: id,
        por: por,
        jugadas: [for (final x in j) (x as num).toInt()],
        estado: (m['estado'] as String?) ?? 'jugando',
        ganador: m['ganador'] as String?,
        creadaEn: (m['creadaEn'] as Timestamp?)?.toDate(),
        cobros: _cobros(m),
      ),
    _ => null,
  };
}

// ---------------------------------------------------------------------------
// Escondidas del gatito bebé
// ---------------------------------------------------------------------------

/// Un escondite: una cosa de la casita (su dibujo sale de la tienda).
class Escondite {
  const Escondite(this.nombre, this.cosa, this.donde);
  final String nombre;

  /// Id de la cosa del catálogo que se dibuja.
  final String cosa;

  /// "detrás del sofá", "en la caja"…
  final String donde;
}

/// Escondidas (`couples/{c}/escondidas/{id}`): uno esconde a un gatito bebé
/// en uno de 9 lugares y el otro lo busca, con 3 intentos y pistas de frío
/// o caliente.
class Escondidas {
  const Escondidas({
    required this.id,
    required this.por,
    required this.escondite,
    required this.bebe,
    this.intentos = const [],
    this.estado = 'buscando',
    this.creadaEn,
    this.cobros = const {},
  });

  static const maxIntentos = 3;

  /// En una cuadrícula de 3 × 3, en este orden.
  static const escondites = [
    Escondite('Sofá', 'sofa_azul', 'detrás del sofá'),
    Escondite('Cama', 'cama_estrellas', 'debajo de la cama'),
    Escondite('Ropero', 'ropero_madera', 'dentro del ropero'),
    Escondite('Caja', 'camita_carton', 'en la caja de cartón'),
    Escondite('Planta', 'planta_monstera', 'detrás de la planta'),
    Escondite('Peluches', 'estante_peluches', 'entre los peluches'),
    Escondite('Refri', 'refri_crema', 'detrás del refri'),
    Escondite('Tina', 'tina_blanca', 'en la tina'),
    Escondite('Árbol', 'arbol_manzano', 'arriba del árbol'),
  ];

  /// Los gatitos bebés que se pueden esconder (assets `bebe_<raza>_a`).
  static const bebes = [
    'naranja',
    'calico',
    'siames',
    'negrito',
    'atigrado',
    'ragdoll',
  ];

  final String id;

  /// Quién lo escondió.
  final String por;

  /// Dónde está (0 a 8).
  final int escondite;

  /// Qué gatito bebé es (de [bebes]).
  final String bebe;

  /// Dónde buscó la pareja, en orden.
  final List<int> intentos;

  /// 'buscando' o 'terminada'.
  final String estado;
  final DateTime? creadaEn;
  final Map<String, Object?> cobros;

  bool get terminada => estado == 'terminada';
  bool get encontrado => intentos.contains(escondite);
  int get quedan => maxIntentos - intentos.length;
  bool puedeCobrar(String uid) => terminada && !cobros.containsKey(uid);

  /// Pasos (de casilla en casilla) entre dos lugares de la cuadrícula.
  static int distancia(int a, int b) =>
      (a ~/ 3 - b ~/ 3).abs() + (a % 3 - b % 3).abs();

  /// La pista después de buscar en [lugar].
  String pista(int lugar) => switch (distancia(lugar, escondite)) {
    0 => '¡Aquí está!',
    1 => '¡Caliente! Está muy cerca',
    2 => 'Tibio…',
    _ => 'Frío, frío',
  };

  /// (los que encontró [yo], los que encontró la pareja).
  static (int, int) marcador(Iterable<Escondidas> partidas, String yo) {
    var mias = 0, suyas = 0;
    for (final p in partidas) {
      if (!p.terminada || !p.encontrado) continue;
      if (p.por == yo) {
        suyas++;
      } else {
        mias++;
      }
    }
    return (mias, suyas);
  }

  static Escondidas? fromDoc(DocumentSnapshot<Map<String, dynamic>> d) =>
      fromMap(d.id, d.data());

  static Escondidas? fromMap(String id, Map<String, dynamic>? m) => switch (m) {
    {'por': final String por, 'escondite': final num e}
        when e >= 0 && e < escondites.length =>
      Escondidas(
        id: id,
        por: por,
        escondite: e.toInt(),
        bebe: bebes.contains(m['bebe']) ? m['bebe'] as String : bebes.first,
        intentos: [
          for (final x in (m['intentos'] as List?) ?? const [])
            if (x is num) x.toInt(),
        ],
        estado: (m['estado'] as String?) ?? 'buscando',
        creadaEn: (m['creadaEn'] as Timestamp?)?.toDate(),
        cobros: _cobros(m),
      ),
    _ => null,
  };
}
