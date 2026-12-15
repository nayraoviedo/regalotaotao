import 'package:cloud_firestore/cloud_firestore.dart';

import 'dibujo.dart';

/// "Teléfono descompuesto" para dos (tipo Gartic Phone).
///
/// Versión nueva (4 pasos por cadena):
///   0. escribes tu frase;
///   1. tu pareja la dibuja;
///   2. tú describes el dibujo de memoria;
///   3. tu pareja dibuja tu descripción.
///
/// Las versiones viejas conservan sus 5 pasos:
///   0. frase, 1. dibujo, 2. descripción, 3. dibujo, 4. descripción.
///
/// Cada uno juega 4 turnos. En la versión nueva el turno es el paso.
/// Para jugar el turno t hace falta que la pareja ya haya hecho los anteriores.
///
/// `couples/{id}/telefonos/{id}`                la partida (progreso de cada uno)
/// `couples/{id}/telefonos/{id}/pasos/{uid}_{n}` cada frase o dibujo
class Telefono {
  const Telefono({
    required this.id,
    required this.por,
    this.progreso = const {},
    this.terminada = false,
    this.cobros = const {},
    this.creadaEn,
    this.favorita = false,
    this.mensajes = const [],
    this.version = 1,
    this.corazones = const {},
  });

  static const turnos = 4;
  static const versionActual = 3;
  static const pasosNuevos = 4;
  static const pasosViejos = 5;
  static const segundosParaVerDibujo = 4;
  static const segundosParaDibujar = 40;
  static const segundosParaDescribir = 20;
  static const segundosRetoRapido = 10;

  /// Chat de la partida.
  static const maxMensajes = 150;
  static const maxMensaje = 120;
  static const rapidas = <String>[
    '¡Ya te toca!',
    'Ya voy',
    'Jajaja',
    '¡Qué lindo dibujo!',
  ];
  static const maxFrase = 80;

  /// Números (x, y…) en total por dibujo (para que el documento no pese
  /// demasiado).
  static const maxPuntos = 16000;

  final String id;
  final String por;

  /// uid → cuántos turnos ya hizo (0 a 4).
  final Map<String, int> progreso;
  final bool terminada;
  final Map<String, String> cobros;
  final DateTime? creadaEn;

  /// Guardada en el álbum de favoritas.
  final bool favorita;

  /// El chat de la partida (para hablar mientras juegan).
  final List<Mensaje> mensajes;

  /// 1 = cadena vieja de 5 pasos; 2 = cadena nueva de 4 pasos.
  final int version;

  /// uid_cadena → paso votado como el más loco.
  final Map<String, int> corazones;

  int get pasos => pasosDe(version);

  int hechos(String uid) => progreso[uid] ?? 0;

  /// Puede jugar su siguiente turno (la pareja ya hizo lo que hace falta).
  bool puedeJugar(String uid, String otro) {
    final t = hechos(uid);
    return t < turnos && (t == 0 || hechos(otro) >= t);
  }

  bool listos(String a, String b) => hechos(a) >= turnos && hechos(b) >= turnos;

  bool puedeCobrar(String uid) => terminada && !cobros.containsKey(uid);

  static int pasosDe(int version) => version >= 2 ? pasosNuevos : pasosViejos;

  /// El turno de cada paso de la cadena.
  static int turnoDe(int paso, [int version = 1]) {
    if (version >= 2) return paso;
    return const [0, 0, 1, 2, 3][paso];
  }

  /// Si el paso lo hace quien es dueño de la cadena.
  static bool delDueno(int paso, [int version = 1]) {
    if (version >= 2) return paso == 0 || paso == 2;
    return paso != 2 && paso != 4;
  }

  /// Reto estable de un dibujo: la misma partida, persona y turno dan
  /// siempre el mismo reto (aunque salgan y vuelvan a entrar).
  static int semillaReto(String telefonoId, String uid, int turno) {
    var h = 0x811c9dc5;
    for (final c in '$telefonoId|$uid|$turno'.codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0x7fffffff;
    }
    return h;
  }

  static RetoDibujo retoPara(String telefonoId, String uid, int turno) {
    final retos = [
      for (final r in RetoDibujo.values)
        if (r != RetoDibujo.ninguna) r,
    ];
    return retos[semillaReto(telefonoId, uid, turno) % retos.length];
  }

  static int colorDelReto(String telefonoId, String uid, int turno, int n) =>
      (semillaReto(telefonoId, uid, turno) ~/ 7) % n;

  /// La frase secreta que la app le da a quien dibuja el paso 0. También
  /// es estable para que no cambie si cierran y vuelven a abrir.
  static String fraseSecreta(String telefonoId, String uid, int turno) =>
      frases[semillaReto('frase|$telefonoId', uid, turno) % frases.length];

  /// Versión 3: lo que hace cada uno en cada turno (para el camino que se
  /// ve arriba mientras juegan).
  static const nombresTurno = <String>[
    'Dibujas',
    'Describes',
    'Dibujas',
    'Adivinas',
  ];

  /// Versión 3: el turno explicado en una frase corta.
  static String queHagoEn(int turno, String pareja) => switch (turno) {
    0 => 'Dibujas la frase secreta que te da la app.',
    1 => 'Miras el dibujo de $pareja y lo describes de memoria.',
    2 => 'Dibujas lo que $pareja describió de tu dibujo.',
    _ => 'Miras el último dibujo de $pareja y adivinas su frase secreta.',
  };

  /// Versión 3: lo que está haciendo la pareja en su turno [turno].
  static String queHaceEn(int turno, String pareja) => switch (turno) {
    0 => '$pareja está dibujando su frase secreta',
    1 => '$pareja está describiendo tu dibujo',
    2 => '$pareja está dibujando lo que describiste',
    _ => '$pareja está adivinando tu frase secreta',
  };

  static String idPaso(String cadena, int paso) => '${cadena}_$paso';

  static String claveCorazon(String uid, String cadena) => '${uid}_$cadena';

  int? corazon(String uid, String cadena) =>
      corazones[claveCorazon(uid, cadena)];

  static String textoConPalabra(String texto, String palabra) {
    var t = texto.trim();
    if (t.isEmpty) return palabra;
    if (t.toLowerCase().contains(palabra.toLowerCase())) return t;
    final espacio = maxFrase - palabra.length - 1;
    if (espacio > 0 && t.length > espacio) {
      t = t.substring(0, espacio).trimRight();
    }
    return '$t $palabra'.trim();
  }

  static Telefono? fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data();
    if (m == null) return null;
    return Telefono(
      id: d.id,
      por: m['por'] as String? ?? '',
      progreso: {
        for (final e in ((m['progreso'] as Map?) ?? const {}).entries)
          '${e.key}': (e.value as num).toInt(),
      },
      terminada: m['estado'] == 'terminada',
      cobros: {
        for (final e in ((m['cobros'] as Map?) ?? const {}).entries)
          if (e.value is String) '${e.key}': e.value as String,
      },
      creadaEn: (m['creadaEn'] as Timestamp?)?.toDate(),
      favorita: m['favorita'] == true,
      mensajes: [
        for (final x in (m['mensajes'] as List?) ?? const [])
          ?Mensaje.fromMap(x),
      ]..sort((a, b) => a.en.compareTo(b.en)),
      version: (m['version'] as num?)?.toInt() ?? 1,
      corazones: {
        for (final e in ((m['corazones'] as Map?) ?? const {}).entries)
          if (e.value is num) '${e.key}': (e.value as num).toInt(),
      },
    );
  }

  /// Ideas por si no se te ocurre qué escribir.
  static const ideas = <String>[
    'Un gato astronauta comiendo pizza',
    'Dos pingüinos bailando en la lluvia',
    'Un pulpo tocando la guitarra',
    'Una nube que llora helado',
    'Un dinosaurio en bicicleta',
    'El sol tomando café',
    'Un perro con lentes leyendo un libro',
    'Una tortuga ganando una carrera',
    'Un gatito durmiendo en una taza',
    'La luna pescando estrellas',
    'Un robot regando flores',
    'Un pez volando en globo',
    'Una abeja con corona',
    'Un fantasma tímido',
    'Un unicornio en la playa',
    'Una ballena en una bañera',
    'Un panda haciendo ejercicio',
    'Una rana en una cita romántica',
    'Un conejo mago',
    'Un caracol muy apurado',
    'Un pastel con patitas',
    'Un oso abrazando un árbol',
    'Un zorro pintando un cuadro',
    'Dos gatitos viendo una película',
    'Un búho estudiando de noche',
    'Una hamburguesa enamorada',
    'Un volcán estornudando',
    'Un cactus que quiere abrazos',
    'Un tiburón con miedo al agua',
    'Una pizza en vacaciones',
  ];

  /// Frases para las partidas nuevas. El banco viejo [ideas] no se toca.
  static const frases = <String>[
    'Un gato que aprende a bailar tango',
    'Dos jirafas tomando chocolate',
    'Un pingüino que vende paraguas',
    'Una nube con zapatos de payaso',
    'Un dragón que tiene miedo a las velas',
    'La luna comiendo palomitas',
    'Un perro que conduce una moto',
    'Una vaca con gafas de sol',
    'Un pulpo que toca la batería',
    'Un dinosaurio usando patines',
    'Una silla que quiere ser astronauta',
    'Un ratón boxeador con guantes rosas',
    'Una tortuga que corre maratones',
    'Un robot que aprende a cocinar',
    'Un fantasma que trabaja de mesero',
    'Una abeja con sombrero de copa',
    'Un león peinándose la melena',
    'Un cangrejo que juega tenis',
    'Una serpiente que usa bufanda',
    'Un koala que vende helados',
    'Un caballo que pinta paisajes',
    'Una ballena en un ascensor',
    'Un zorro que arregla relojes',
    'Dos tortugas jugando ajedrez',
    'Un gato que lee el periódico',
    'Una rana que da clases de yoga',
    'Un oso que toca el violín',
    'Un conejo que hace magia con zanahorias',
    'Una jirafa usando una escalera',
    'Un tiburón con ruedas',
    'Un búho que vende lentes',
    'Una araña que teje suéteres',
    'Un camello en una bicicleta',
    'Una foca que canta ópera',
    'Un pingüino que esquía',
    'Una mariquita con paraguas',
    'Un tigre que toma siesta',
    'Un panda que hace malabares',
    'Una estrella que pide deseos',
    'Un caracol que gana una carrera',
    'Un pato que usa monociclo',
    'Una oveja con cabello de colores',
    'Un elefante que salta cuerda',
    'Un gato que maneja un taxi',
    'Una mariposa con mochila',
  ];

  /// Palabras simples para el paso de describir.
  static const palabras = <String>[
    'pizza',
    'gato',
    'nube',
    'bicicleta',
    'castillo',
    'helado',
    'dragón',
    'playa',
    'robot',
    'sandía',
    'tren',
    'estrella',
    'zapato',
    'pulpo',
    'montaña',
    'pastel',
    'globo',
    'tortuga',
    'ventana',
    'sombrero',
    'jirafa',
    'reloj',
    'flor',
    'barco',
    'ratón',
    'luna',
    'paraguas',
    'queso',
    'fuego',
    'guitarra',
    'silla',
    'mariposa',
  ];
}

/// Reto al azar de un dibujo (versión 3). [ninguna] no se guarda en el
/// documento del paso.
enum RetoDibujo {
  ninguna('', 'Sin reto'),
  unaLinea('unaLinea', 'Una sola línea'),
  aCiegas('aCiegas', 'A ciegas'),
  unColor('unColor', 'Un solo color'),
  rapido('rapido', 'Rápido'),
  alReves('alReves', 'Pantalla al revés');

  const RetoDibujo(this.codigo, this.nombre);

  /// Valor que se guarda en el campo `reto` (vacío para [ninguna]).
  final String codigo;
  final String nombre;

  String get ayuda => switch (this) {
    ninguna => 'Dibuja como siempre.',
    unaLinea => 'Al levantar el dedo ya no puedes dibujar más.',
    aCiegas => 'No ves los trazos hasta terminar.',
    unColor => 'Solo puedes usar un color.',
    rapido => 'Tienes $Telefono.segundosRetoRapido segundos.',
    alReves => 'El papel está al revés.',
  };

  static RetoDibujo? porCodigo(String? codigo) {
    for (final r in values) {
      if (r.codigo == codigo) return r;
    }
    return null;
  }
}

/// Un paso de una cadena: una frase o un dibujo.
class PasoTelefono {
  const PasoTelefono({
    required this.cadena,
    required this.paso,
    required this.por,
    this.texto,
    this.palabra,
    this.frase,
    this.reto,
    this.trazos = const [],
    this.version = 1,
  });

  final String cadena;
  final int paso;
  final String por;
  final String? texto;

  /// Palabra obligatoria del paso de describir (versión 2 y 3).
  final String? palabra;

  /// Frase secreta original (solo el dibujo del paso 0 de la versión 3).
  final String? frase;

  /// Código de [RetoDibujo] (solo dibujos de la versión 3).
  final String? reto;
  final List<Trazo> trazos;

  /// Versión de la partida: decide qué pasos son dibujos.
  final int version;

  static bool dibujoEn(int version, int paso) =>
      version >= 3 ? paso == 0 || paso == 2 : paso == 1 || paso == 3;

  bool get esDibujo => dibujoEn(version, paso);

  RetoDibujo? get retoDibujo => RetoDibujo.porCodigo(reto);

  Map<String, Object> toMap() => {
    'cadena': cadena,
    'n': paso,
    'por': por,
    'texto': ?texto,
    'palabra': ?palabra,
    'frase': ?frase,
    'reto': ?reto,
    if (esDibujo)
      'trazos': [
        for (final t in trazos) {'p': t.puntos, 'c': t.color, 'g': t.grosor},
      ],
  };

  static PasoTelefono? fromDoc(
    DocumentSnapshot<Map<String, dynamic>> d, {
    int version = 1,
  }) {
    final m = d.data();
    if (m == null) return null;
    final lista = (m['trazos'] as List?) ?? const [];
    return PasoTelefono(
      cadena: m['cadena'] as String? ?? '',
      paso: (m['n'] as num?)?.toInt() ?? 0,
      por: m['por'] as String? ?? '',
      texto: m['texto'] as String?,
      palabra: m['palabra'] as String?,
      frase: m['frase'] as String?,
      reto: m['reto'] as String?,
      version: version,
      trazos: [
        for (var i = 0; i < lista.length; i++)
          if (lista[i] case final Map t)
            Trazo(
              n: i,
              puntos: [for (final x in (t['p'] as List)) (x as num).toInt()],
              color: (t['c'] as num?)?.toInt() ?? 0,
              grosor: (t['g'] as num?)?.toInt() ?? 14,
            ),
      ],
    );
  }
}
