import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';

/// Juegos de pareja cortitos que dan pescaditos para la casita.
///
/// Se juegan por turnos y sin estar conectados a la vez: uno empieza y
/// responde sus 5 preguntas, al otro le llega un aviso y responde cuando
/// pueda. Cuando los dos respondieron se ven los resultados y cada uno
/// gana pescaditos según cuántas respuestas coincidieron.
enum Juego {
  /// "¿Quién es más probable que…?": cada uno elige a uno de los dos
  /// gatitos; si eligieron al mismo, coinciden.
  probable(
    id: 'probable',
    titulo: '¿Quién es más probable?',
    descripcion:
        'Cada uno elige a qué gatito le queda la frase. '
        'Vean en cuántas piensan igual.',
    dibujo: 'assets/images/juego_probable.png',
  ),

  /// Adivina mis respuestas: quien empieza responde sobre sí y el otro
  /// intenta adivinar qué dijo.
  adivina(
    id: 'adivina',
    titulo: 'Adivina mis respuestas',
    descripcion:
        'Uno responde sobre sí y el otro adivina qué dijo. '
        '¿Cuánto se conocen?',
    dibujo: 'assets/images/juego_adivina.png',
  );

  const Juego({
    required this.id,
    required this.titulo,
    required this.descripcion,
    required this.dibujo,
  });

  /// Lo que se guarda en Firestore.
  final String id;
  final String titulo;
  final String descripcion;

  /// Dibujo de la tarjeta (PNG con fondo transparente, reemplazable).
  final String dibujo;

  static Juego? deId(String? id) {
    for (final j in values) {
      if (j.id == id) return j;
    }
    return null;
  }

  /// Cuántas preguntas tiene el mazo de este juego.
  int get totalPreguntas => switch (this) {
    probable => Juegos.probables.length,
    adivina => Juegos.adivinanzas.length,
  };
}

/// Una pregunta de "Adivina mis respuestas": un tema y sus opciones.
/// Quien responde ve "Sobre ti", quien adivina ve "¿Qué dijo…?".
///
/// También sirve para las preguntas que escribe uno mismo: en "¿Quién es
/// más probable?" solo se usa [tema] (la frase) y [opciones] va vacía.
class Adivinanza {
  const Adivinanza(this.tema, this.opciones);
  final String tema;
  final List<String> opciones;

  /// Largo máximo de lo que se escribe (las reglas lo revisan igual).
  static const maxTema = 120;
  static const maxOpcion = 60;

  Map<String, Object> toMap() => {
    'texto': tema,
    if (opciones.isNotEmpty) 'opciones': opciones,
  };

  static Adivinanza? fromMap(Object? m) {
    if (m is! Map) return null;
    final texto = m['texto'];
    if (texto is! String) return null;
    return Adivinanza(texto, [
      for (final o in (m['opciones'] as List? ?? const [])) '$o',
    ]);
  }
}

class Juegos {
  Juegos._();

  /// Preguntas por partida.
  static const preguntasPorPartida = 5;

  /// Partidas por persona y por día que dan pescaditos (después se puede
  /// seguir jugando, pero ya sin premio).
  static const partidasConPremio = 3;

  /// Pescaditos por partida: 4 por jugar y 2 más por cada coincidencia
  /// (de 4 a 14). Las reglas de Firestore lo calculan igual.
  static const porJugar = 4;
  static const porCoincidencia = 2;
  static int premio(int aciertos) => porJugar + porCoincidencia * aciertos;

  /// Lo más que se puede ganar en un día jugando.
  static int get maximoDelDia =>
      partidasConPremio * premio(preguntasPorPartida);

  /// Elige [preguntasPorPartida] preguntas al azar del mazo de [juego],
  /// tratando de no repetir las de [usadas] (las de partidas recientes).
  static List<int> elegir(Juego juego, Set<int> usadas, [math.Random? r]) =>
      elegirVarias(juego, usadas, preguntasPorPartida, r);

  /// Número que se guarda en `preguntas` cuando la escribió uno mismo
  /// (el texto va en `propias`).
  static const propia = -1;

  /// Elige [n] preguntas al azar, primero las que no están en [usadas].
  static List<int> elegirVarias(
    Juego juego,
    Set<int> usadas,
    int n, [
    math.Random? r,
  ]) {
    final rnd = r ?? math.Random();
    final todas = List.generate(juego.totalPreguntas, (i) => i);
    final nuevas = todas.where((i) => !usadas.contains(i)).toList()
      ..shuffle(rnd);
    final viejas = todas.where(usadas.contains).toList()..shuffle(rnd);
    return [...nuevas, ...viejas].take(n).toList();
  }

  /// Las preguntas del mazo actual, a partir de las preguntas que salieron
  /// en orden (cada vez que se completa el mazo, se empieza otro).
  static Set<int> usadasDelCiclo(
    Iterable<List<int>> partidasEnOrden,
    int total,
  ) {
    final usadas = <int>{};
    for (final preguntas in partidasEnOrden) {
      for (final n in preguntas) {
        if (n < 0 || n >= total) continue;
        if (usadas.length >= total) usadas.clear();
        usadas.add(n);
      }
    }
    if (usadas.length >= total) usadas.clear();
    return usadas;
  }

  /// Para agregar preguntas, súmalas AL FINAL de la lista: las partidas
  /// guardan el número de cada pregunta.
  static const probables = <String>[
    'se duerma a mitad de una película',
    'llore con un comercial',
    'se coma el último pedazo de pizza sin preguntar',
    'llegue tarde a una cita',
    'adopte otro gatito sin avisar',
    'se pierda aunque tenga el GPS prendido',
    'le hable a los gatitos de la calle',
    'busque el celular mientras lo tiene en la mano',
    'pida perdón primero después de una pelea',
    'planee un viaje sorpresa',
    'cante a todo pulmón en la ducha',
    'se ría en el momento más serio',
    'gaste todo en snacks',
    'se desvele viendo videos',
    'organice todo con listas y alarmas',
    'se ponga a bailar en el supermercado',
    'regale algo hecho a mano',
    'le tome mil fotos a la comida antes de comer',
    'vea la misma película por quinta vez',
    'termine una serie en un fin de semana',
    'pida lo mismo de siempre en el restaurante',
    'diga "cinco minutitos más" en la mañana',
    'le hable con voz chiquita a un gatito',
    'empiece una dieta el lunes y la deje el martes',
    'sobreviva a un apocalipsis zombi',
    'compre algo solo porque es lindo',
    'olvide una fecha importante',
    'se ría de sus propios chistes antes de terminarlos',
    'mande un audio de cinco minutos',
    'se mude a otro país por aventura',
    'llene la casa de plantas',
    'coma el postre antes que la comida',
    'pase horas eligiendo qué ver y al final no vea nada',
    'mande el primer "te extraño" del día',
    'cuide al otro con sopita cuando se enferma',
    'grite en una película de terror',
    'gane un juego de mesa y lo presuma una semana',
    'haga trampa en un juego de mesa',
    'llore en una boda',
    'sienta celos de un gatito',
    'cocine algo nuevo y le salga rico',
    'diga "te amo" primero',
    'se ofrezca a cargar todas las bolsas',
    'se ponga a hablar con cualquiera en una fila',
    'guarde los envoltorios de los regalos',
    'guarde la última galleta para el otro',
    'hable con las plantas como si fueran personas',
    'se quede viendo la lluvia sin decir nada',
    'se ría diez minutos después del chiste',
    'pida probar de todo lo que pides',
    'prepare café o té para los dos sin preguntar',
    'se lleve el celular al baño y se quede media hora',
    'se ponga a ordenar cuando está nervioso',
    'tenga una taza favorita y no deje que nadie la use',
    'se aprenda la letra de una canción sin querer',
    'le ponga nombre a todos los objetos de la casa',
    'se quede dormido abrazando la almohada',
    'pida comida a domicilio un domingo lluvioso',
    'empiece a limpiar una sola cosa y termine con toda la casa',
    'se quede mirando al gatito sin hacer nada más',
    'quiera ver fotos antiguas de los dos',
    'se ría de un video de gatitos hasta llorar',
    'diga "ya casi llegamos" cuando falta media hora',
    'le lleve un vaso de agua al otro sin que se lo pida',
    'se ponga a cantar mientras cocina',
    'se coma las palomitas antes de que empiece la película',
    'se asuste con su propio reflejo',
    'se ponga a ver videos de casas que nunca va a comprar',
    'se ría cuando alguien se cae en la película',
    'quiera un abrazo antes de dormir',
    'se quede viendo al otro con carita de enamorado',
    'se emocione más comprando útiles que usándolos',
    'tenga una canción pegada todo el día',
    'se quede con las ganas de pedir más postre',
    'se ofrezca a elegir la película y luego se duerma',
  ];

  static const adivinanzas = <Adivinanza>[
    Adivinanza('Un domingo libre ideal', [
      'Dormir hasta tarde',
      'Salir a pasear',
      'Maratón de series',
      'Ver a la familia o amigos',
    ]),
    Adivinanza('Un antojo perfecto', [
      'Pizza',
      'Algo dulce',
      'Papas fritas',
      'Comida casera',
    ]),
    Adivinanza('La película que más disfruto', [
      'Comedia',
      'Terror',
      'Romance',
      'Animación',
    ]),
    Adivinanza('Si fuera un animal sería', [
      'Un gatito',
      'Un perrito',
      'Un pajarito',
      'Un panda',
    ]),
    Adivinanza('Cómo me gusta que me demuestres cariño', [
      'Palabras bonitas',
      'Abrazos y besos',
      'Tiempo juntos',
      'Detallitos',
    ]),
    Adivinanza('Cuando estoy triste prefiero', [
      'Que me abracen',
      'Estar a solas un rato',
      'Hablarlo',
      'Distraerme con algo',
    ]),
    Adivinanza('Mi momento favorito del día', [
      'La mañana',
      'La tarde',
      'La noche',
      'La madrugada',
    ]),
    Adivinanza('Para una cita prefiero', [
      'Una cena bonita',
      'Un picnic',
      'Ir al cine',
      'Quedarnos en casa',
    ]),
    Adivinanza('El superpoder que elegiría', [
      'Volar',
      'Teletransportarme',
      'Leer mentes',
      'Detener el tiempo',
    ]),
    Adivinanza('Mi bebida favorita', [
      'Café',
      'Té',
      'Chocolate caliente',
      'Jugo o refresco',
    ]),
    Adivinanza('En vacaciones prefiero', [
      'Playa',
      'Montaña',
      'Una ciudad nueva',
      'Quedarme en casa',
    ]),
    Adivinanza('Lo que más me relaja', [
      'Escuchar música',
      'Dormir',
      'Comer algo rico',
      'Hablar contigo',
    ]),
    Adivinanza('Si ganara la lotería, lo primero sería', [
      'Viajar',
      'Comprar una casa',
      'Ayudar a mi familia',
      'Ahorrar',
    ]),
    Adivinanza('Mi estación favorita', [
      'Primavera',
      'Verano',
      'Otoño',
      'Invierno',
    ]),
    Adivinanza('Lo que más miedo me da', [
      'Las arañas',
      'La oscuridad',
      'Las alturas',
      'Hablar en público',
    ]),
    Adivinanza('Cuando hace frío prefiero', [
      'Cobijas y siesta',
      'Una sopita caliente',
      'Un abrazo',
      'Salir igual',
    ]),
    Adivinanza('Mi postre favorito', ['Helado', 'Torta', 'Galletas', 'Fruta']),
    Adivinanza('Con lo que más me río', [
      'Memes',
      'Videos de gatitos',
      'Tus chistes',
      'Mis propios chistes',
    ]),
    Adivinanza('La tarea de la casa que menos me gusta', [
      'Lavar platos',
      'Barrer',
      'Lavar ropa',
      'Cocinar',
    ]),
    Adivinanza('Mi forma favorita de hablar contigo', [
      'Llamada',
      'Videollamada',
      'Mensajes',
      'Audios',
    ]),
    Adivinanza('Lo primero que hago al despertar', [
      'Ver el celular',
      'Quedarme cinco minutitos más',
      'Tomar agua o café',
      'Darte los buenos días',
    ]),
    Adivinanza('El regalo que más me gusta', [
      'Algo hecho a mano',
      'Algo útil',
      'Una salida juntos',
      'Una sorpresa cualquiera',
    ]),
    Adivinanza('Si fuera uno de los gatitos, sería el que', [
      'Duerme todo el día',
      'Pide comida a las 3 a. m.',
      'Tira cosas de la mesa',
      'Pide mimos todo el rato',
    ]),
    Adivinanza('Mi color favorito', [
      'Azul',
      'Rosa o rojo',
      'Verde',
      'Amarillo o naranja',
    ]),
    Adivinanza('La comida del día que más disfruto', [
      'Desayuno',
      'Almuerzo',
      'Cena',
      'Picar entre comidas',
    ]),
    Adivinanza('Mi cumpleaños perfecto', [
      'Fiesta con todos',
      'Cena tranquila',
      'Un viaje',
      'Algo sencillo en casa',
    ]),
    Adivinanza('Cuando veo una serie', [
      'Un capítulo por día',
      'Maratón hasta terminarla',
      'Solo si la vemos juntos',
      'La dejo a medias',
    ]),
    Adivinanza('Prefiero', ['Perros', 'Gatos', 'Los dos', 'Plantitas']),
    Adivinanza('Lo que más extraño cuando no estamos juntos', [
      'Tus abrazos',
      'Tu voz',
      'Reírnos juntos',
      'No hacer nada juntos',
    ]),
    Adivinanza('Si pudiera vivir en otra época', [
      'En el pasado',
      'En el futuro',
      'Me quedo en esta',
      'En un mundo de fantasía',
    ]),
    Adivinanza('Lo que siempre se me antoja', [
      'Un postre',
      'Una siesta',
      'Un abrazo largo',
      'Una tarde de películas',
    ]),
    Adivinanza('Si tuviéramos una mascota más, sería', [
      'Otro gatito',
      'Un perrito',
      'Un conejo',
      'Un dragón de juguete',
    ]),
    Adivinanza('Lo que más me gusta de nuestra casa', [
      'La cama',
      'La cocina',
      'El rincón de los gatitos',
      'La puerta para salir juntos',
    ]),
    Adivinanza('Cuando no puedo dormir, hago', [
      'Veo videos',
      'Leo',
      'Te escribo',
      'Me quedo pensando',
    ]),
    Adivinanza('Mi lugar feliz es', [
      'Mi cama',
      'Un café tranquilo',
      'El mar',
      'Donde estés tú',
    ]),
    Adivinanza('Lo que siempre se me olvida', [
      'Las llaves',
      'El celular',
      'Los nombres',
      'Comprar algo',
    ]),
    Adivinanza('Lo que hago cuando estoy aburrido', [
      'Veo videos',
      'Como algo',
      'Te escribo',
      'Ordeno algo',
    ]),
    Adivinanza('Si cocináramos juntos, yo sería el que', [
      'Pica',
      'Prueba',
      'Ordena',
      'Se quema',
    ]),
    Adivinanza('Mi talento escondido es', [
      'Cantar',
      'Bailar',
      'Cocinar',
      'Hacer reír',
    ]),
    Adivinanza('El desayuno que más me gusta', [
      'Algo dulce',
      'Algo salado',
      'Café y nada más',
      'Desayunar contigo',
    ]),
    Adivinanza('Lo que más me gusta de una cita', [
      'La comida',
      'La conversación',
      'Caminar juntos',
      'El postre',
    ]),
    Adivinanza('Lo que más me gusta de ti', [
      'Tu risa',
      'Tu forma de cuidarme',
      'Tu paciencia',
      'Tu carita cuando duermes',
    ]),
    Adivinanza('Mi canción para cantar a gritos', [
      'Una de fiesta',
      'Una romántica',
      'Una triste',
      'Una que no me sé',
    ]),
    Adivinanza('Lo que me pondría si fuera a una fiesta', [
      'Algo cómodo',
      'Algo elegante',
      'Algo brillante',
      'Lo primero que encuentre',
    ]),
    Adivinanza('El olor que más me gusta', [
      'Café',
      'Lluvia',
      'Comida recién hecha',
      'Tu perfume',
    ]),
    Adivinanza('Lo que más me gusta de tu risa', [
      'Que se contagia',
      'Que suena fuerte',
      'Que te brillan los ojos',
      'Que me hace reír',
    ]),
    Adivinanza('Lo que más me cuesta hacer en la mañana', [
      'Levantarme',
      'Desayunar',
      'Hablar',
      'Elegir qué ponerme',
    ]),
    Adivinanza('Cuando tengo hambre y no sé qué comer', [
      'Pido algo',
      'Cocino lo primero',
      'Como fruta',
      'Te pregunto a ti',
    ]),
    Adivinanza('El nombre que le pondría a otro gatito', [
      'Mochi',
      'Panqué',
      'Nube',
      'Capuchino',
    ]),
    Adivinanza('Lo que más me gusta de los gatitos', [
      'Sus maullidos',
      'Sus siestas',
      'Sus travesuras',
      'Sus ojitos',
    ]),
    Adivinanza('Si fuera una fruta, sería', [
      'Fresa',
      'Mango',
      'Sandía',
      'Limón',
    ]),
    Adivinanza('La app que más abro', [
      'Mensajes',
      'Videos',
      'Redes sociales',
      'La de nosotros',
    ]),
    Adivinanza('Lo que siempre llevo en mi bolso o bolsillo', [
      'Celular',
      'Llaves',
      'Pañuelos',
      'Algo de comer',
    ]),
    Adivinanza('La primera cosa que noté de ti', [
      'Tu sonrisa',
      'Tu voz',
      'Tu forma de ser',
      'Tu estilo',
    ]),
    Adivinanza('Lo que más me gusta de viajar contigo', [
      'Probar comida',
      'Ver lugares nuevos',
      'Las fotos',
      'Perdernos juntos',
    ]),
    Adivinanza('Si tuviéramos una casa más grande, tendríamos', [
      'Más gatitos',
      'Un cuarto de juegos',
      'Un jardín',
      'Un cuarto para invitados',
    ]),
    Adivinanza('Lo que más me gusta de una película', [
      'La historia',
      'Los personajes',
      'La música',
      'La comida del cine',
    ]),
    Adivinanza('Lo que hago cuando estoy nervioso', [
      'Camino',
      'Como',
      'Hablo mucho',
      'Me quedo callado',
    ]),
    Adivinanza('Lo que me gustaría aprender contigo', [
      'Bailar',
      'Cocinar',
      'Un idioma',
      'Tocar un instrumento',
    ]),
    Adivinanza('Lo que más me gustaría encontrar en la nevera', [
      'Postre',
      'Comida rica',
      'Fruta',
      'Nada',
    ]),
  ];
}

/// Una partida: `couples/{id}/juegos/{id}`.
///
/// - `juego`: `probable` o `adivina`
/// - `preguntas`: los números de las 5 preguntas del mazo
/// - `por`: quien empezó (en "Adivina", quien responde sobre sí)
/// - `respuestas`: `{uid: [5 respuestas]}`. En "¿Quién es más probable?"
///   cada respuesta es el uid elegido; en "Adivina", el número de opción.
/// - `propias`: `{"2": {texto, opciones}}` las preguntas que escribió
///   quien empezó (en `preguntas` van como [Juegos.propia])
/// - `terminada`: los dos ya respondieron
/// - `cobros`: `{uid: id del movimiento de pescaditos}` (o `tope` si ese
///   día ya no daba pescaditos)
class Partida {
  const Partida({
    required this.id,
    required this.juego,
    required this.preguntas,
    required this.por,
    required this.respuestas,
    this.propias = const {},
    this.cobros = const {},
    this.creadaEn,
    this.terminadaEn,
  });

  /// Lo que se guarda en `cobros` cuando ya no quedaban partidas con
  /// premio ese día.
  static const sinPremio = 'tope';

  final String id;
  final Juego juego;
  final List<int> preguntas;
  final String por;
  final Map<String, List<Object>> respuestas;

  /// Las preguntas que escribió quien empezó, por posición.
  final Map<int, Adivinanza> propias;
  final Map<String, String> cobros;
  final DateTime? creadaEn;
  final DateTime? terminadaEn;

  static Partida? fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data();
    final juego = Juego.deId(m?['juego'] as String?);
    if (m == null || juego == null) return null;
    return Partida(
      id: d.id,
      juego: juego,
      preguntas: [
        for (final p in (m['preguntas'] as List? ?? const []))
          (p as num).toInt(),
      ],
      por: m['por'] as String? ?? '',
      respuestas: {
        for (final e in ((m['respuestas'] as Map?) ?? const {}).entries)
          e.key as String: [
            for (final r in (e.value as List? ?? const [])) r as Object,
          ],
      },
      propias: {
        for (final e in ((m['propias'] as Map?) ?? const {}).entries)
          if ((int.tryParse('${e.key}'), Adivinanza.fromMap(e.value)) case (
            final i?,
            final a?,
          ))
            i: a,
      },
      cobros: {
        for (final e in ((m['cobros'] as Map?) ?? const {}).entries)
          e.key as String: '${e.value}',
      },
      creadaEn: (m['creadaEn'] as Timestamp?)?.toDate(),
      terminadaEn: (m['terminadaEn'] as Timestamp?)?.toDate(),
    );
  }

  bool get terminada => respuestas.length >= 2;
  bool respondio(String uid) => respuestas.containsKey(uid);

  /// Le toca responder a [uid].
  bool teToca(String uid) => !terminada && !respondio(uid);

  /// Ya terminó y [uid] todavía no vio los resultados (ni cobró).
  bool resultadosNuevos(String uid) =>
      terminada && respondio(uid) && !cobros.containsKey(uid);

  /// Cuántas respuestas coincidieron entre los dos.
  int get aciertos {
    if (!terminada) return 0;
    final [a, b] = respuestas.values.take(2).toList();
    var n = 0;
    for (var i = 0; i < math.min(a.length, b.length); i++) {
      if (a[i] == b[i]) n++;
    }
    return n;
  }

  /// La respuesta [i] coincidió.
  bool coincide(int i) {
    if (!terminada) return false;
    final [a, b] = respuestas.values.take(2).toList();
    return i < a.length && i < b.length && a[i] == b[i];
  }

  int get premio => Juegos.premio(aciertos);

  /// El texto de la pregunta [i] de esta partida.
  String probable(int i) => preguntaDe(juego, preguntas[i], propias[i]).tema;
  Adivinanza adivinanza(int i) => preguntaDe(juego, preguntas[i], propias[i]);

  /// La pregunta [n] del mazo de [juego], o la [propia] si la escribieron.
  static Adivinanza preguntaDe(Juego juego, int n, [Adivinanza? propia]) {
    if (propia != null) return propia;
    return switch (juego) {
      Juego.probable when n >= 0 && n < Juegos.probables.length => Adivinanza(
        Juegos.probables[n],
        const [],
      ),
      Juego.adivina when n >= 0 && n < Juegos.adivinanzas.length =>
        Juegos.adivinanzas[n],
      _ => const Adivinanza('…', []),
    };
  }

  /// Escribió alguna pregunta propia.
  bool get conPropias => propias.isNotEmpty;
}
