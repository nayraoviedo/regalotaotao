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
  static List<int> elegir(
    Juego juego,
    Set<int> usadas, [
    math.Random? r,
    Set<int> recientes = const {},
  ]) => elegirVarias(juego, usadas, preguntasPorPartida, r, recientes);

  /// Número que se guarda en `preguntas` cuando la escribió uno mismo
  /// (el texto va en `propias`).
  static const propia = -1;

  /// Elige [n] preguntas al azar, primero las que no están en [usadas].
  ///
  /// [recientes] son las de las últimas partidas: aunque el mazo vuelva a
  /// empezar, esas quedan para el final, así no se repiten seguidas.
  static List<int> elegirVarias(
    Juego juego,
    Set<int> usadas,
    int n, [
    math.Random? r,
    Set<int> recientes = const {},
  ]) {
    final rnd = r ?? math.Random();
    final todas = List.generate(juego.totalPreguntas, (i) => i);
    List<int> mezcla(bool Function(int) cuales) =>
        todas.where(cuales).toList()..shuffle(rnd);
    bool nueva(int i) => !usadas.contains(i);
    return [
      ...mezcla((i) => nueva(i) && !recientes.contains(i)),
      ...mezcla((i) => nueva(i) && recientes.contains(i)),
      ...mezcla((i) => !nueva(i) && !recientes.contains(i)),
      ...mezcla((i) => !nueva(i) && recientes.contains(i)),
    ].take(n).toList();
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
    'se tropiece con sus propios pies',
    'se quede despierto hasta el amanecer hablando',
    'pida ayuda para abrir un frasco',
    'guarde capturas de pantalla de los mensajes bonitos',
    'se ponga a llorar con un video de reencuentros',
    'se olvide de dónde dejó las llaves',
    'le ponga apodos raros al otro',
    'proponga una pijamada un viernes',
    'se pierda en un centro comercial',
    'se gaste la plata del mes en un antojo',
    'aprenda un baile de internet',
    'se quede dormido en el bus o en el auto',
    'se ponga a cantar la canción equivocada',
    'le cuente un secreto a los gatitos',
    'se coma la comida del otro "solo para probar"',
    'hable dormido',
    'deje que el café se enfríe por andar en otra cosa',
    'organice una sorpresa de cumpleaños',
    'se emocione con la primera nevada o la primera lluvia',
    'llore de risa en un lugar donde hay que estar callados',
    'se ponga a ver fotos de gatitos en vez de trabajar',
    'compre una planta y se le olvide regarla',
    'gane una discusión con datos de internet',
    'mande stickers en vez de palabras',
    'se aprenda los nombres de todos los vecinos',
    'le robe la almohada al otro',
    'pida postre aunque diga que está lleno',
    'se quede pegado mirando el mar',
    'se ponga a contar estrellas',
    'le pida al otro que le cuente un cuento para dormir',
    'se haga amigo del mesero',
    'se pierda buscando la mejor foto para su perfil',
    'pida perdón a un mueble después de chocarse',
    'le tenga miedo a una polilla',
    'le compre algo al otro "porque se acordó"',
    'abra los regalos antes de tiempo',
    'se quede escuchando la misma canción todo el día',
    'sea el primero en decir "buenos días"',
    'sea el último en colgar la llamada',
    'se olvide de comer por estar jugando',
    'mire una película de terror tapándose los ojos',
    'tenga las uñas pintadas de colores raros',
    'se ponga a ordenar el clóset a medianoche',
    'haga una lista de pros y contras para elegir una pizza',
    'termine el rompecabezas antes que el otro',
    'se ría con los memes más viejos',
    'le hable al celular cuando se traba',
    'se ponga a cocinar a las tres de la mañana',
    'quiera adoptar todos los perritos de la calle',
    'escriba poemas a escondidas',
    'se desvele planeando el futuro',
    'llore al terminar un libro',
    'llegue antes de tiempo a todo',
    'haga un drama por un resfriado',
    'sea el más competitivo jugando cartas',
    'se quede callado cuando está enojado',
    'se ponga a bailar cuando suena su canción favorita',
    'se coma todo el chocolate de la casa',
    'tome mil fotos del atardecer',
    'se ponga ropa cómoda apenas llega a casa',
    'tenga una lista de lugares para visitar juntos',
    'le ponga nombre a las plantas',
    'se olvide del cumpleaños de un amigo',
    'haga reír al otro cuando está triste',
    'se ofrezca a lavar los platos',
    'deje los platos "remojando" hasta el otro día',
    'pierda los audífonos todas las semanas',
    'le den nervios hablar por teléfono con desconocidos',
    'se ría de su propia foto de carnet',
    'quiera ver el amanecer juntos',
    'le dé la mitad de su postre al otro',
    'se ponga a jugar con los gatitos en vez de dormir',
    'salude a los perritos antes que a sus dueños',
    'cambie de corte de pelo sin avisar',
    'tenga una colección de algo extraño',
    'se tome en serio un juego de niños',
    'le cuente sus sueños raros al otro en la mañana',
    'duerma con medias',
    'se acuerde de lo que el otro dijo hace meses',
    'se lleve un recuerdo de cada viaje',
    'aprenda a cocinar el plato favorito del otro',
    'se emocione con los fuegos artificiales',
    'sobreviva una semana sin internet',
    'se gane un premio en una rifa',
    'se quede viendo videos de cocina sin cocinar nunca',
    'use el mismo pijama tres días seguidos',
    'deje notas escondidas para el otro',
    'sea el primero en dormirse en una pijamada',
    'diga "ya me voy" y se quede una hora más',
    'le dé de comer a las palomas en el parque',
    'se olvide de lo que iba a decir a mitad de la frase',
    'se ponga a cantar en el auto con las ventanas abiertas',
    'se haga experto en un tema por un video de diez minutos',
    'se meta a la cama con los pies helados',
    'se acabe la batería del celular primero',
    'esconda dulces para no compartirlos',
    'llore viendo dibujos animados',
    'se ponga a buscar el control remoto que tiene al lado',
    'quiera decorar para Navidad en noviembre',
    'se ponga los audífonos y se olvide del mundo',
    'tenga una pelea con la impresora',
    'le hable en otro idioma al gatito',
    'se emocione al ver un arcoíris',
    'se compre un libro y no lo lea',
    'abrace al otro sin razón',
    'pida "una foto más" diez veces',
    'se ofrezca a cocinar y termine pidiendo delivery',
    'le cuente a todo el mundo lo mucho que ama al otro',
    'se quede dormido con la luz prendida',
    'se ponga a reorganizar los muebles un domingo',
    'pierda una apuesta y tenga que cumplirla',
    'diga que no tiene hambre y después se coma todo',
    'se ponga una canción triste cuando llueve',
    'vea el mismo video gracioso veinte veces',
    'se acuerde del aniversario sin alarma',
    'le escriba una carta a mano al otro',
    'se ría tanto que no pueda terminar de contar algo',
    'haga planes para dentro de diez años',
    'quiera una pijama de animalito',
    'se duerma primero en una videollamada',
    'se emocione con un nuevo sabor de helado',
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
    Adivinanza('Mi forma favorita de pasar una tarde lluviosa', [
      'Ver películas',
      'Dormir una siesta',
      'Cocinar algo rico',
      'Leer o dibujar',
    ]),
    Adivinanza('Mi sabor de helado favorito', [
      'Chocolate',
      'Vainilla',
      'Frutilla (fresa)',
      'Algo raro y nuevo',
    ]),
    Adivinanza('Lo que más disfruto de un viaje', [
      'Planearlo',
      'El camino',
      'Llegar al lugar',
      'Volver a casa',
    ]),
    Adivinanza('Si fuera un mueble de la casita, sería', [
      'El sofá',
      'La cama',
      'La lámpara',
      'La mesa',
    ]),
    Adivinanza('Mi manera de saludar a los gatitos', [
      'Con voz chiquita',
      'Con muchos besos',
      'Con un apodo',
      'Sin molestarlos',
    ]),
    Adivinanza('Cuando me enojo, necesito', [
      'Espacio',
      'Hablarlo ya',
      'Comer algo',
      'Un abrazo',
    ]),
    Adivinanza('Mi tipo de música para cocinar', [
      'Pop',
      'Rock',
      'Baladas',
      'En silencio',
    ]),
    Adivinanza('Mi plan para un viernes en la noche', [
      'Salir',
      'Pedir comida',
      'Jugar algo',
      'Dormir temprano',
    ]),
    Adivinanza('Lo que primero miro en un menú', [
      'Lo más rico',
      'Lo más barato',
      'Los postres',
      'Lo de siempre',
    ]),
    Adivinanza('La fruta que más me gusta', [
      'Mango',
      'Frutilla (fresa)',
      'Sandía',
      'Plátano',
    ]),
    Adivinanza('Si tuviera un día libre sorpresa', [
      'Dormiría',
      'Saldría de paseo',
      'Haría algo pendiente',
      'Lo pasaría contigo',
    ]),
    Adivinanza('Mi manera de pedir perdón', [
      'Con palabras',
      'Con un abrazo',
      'Con un detalle',
      'Con comida',
    ]),
    Adivinanza('Mi forma de celebrar algo bueno', [
      'Comer rico',
      'Contárselo a todos',
      'Darme un gusto',
      'Bailar',
    ]),
    Adivinanza('Mi clima ideal', [
      'Soleado',
      'Nublado',
      'Lluvioso',
      'Con nieve',
    ]),
    Adivinanza('Lo que haría en una isla desierta', [
      'Construir una casita',
      'Pescar',
      'Buscar la salida',
      'Dormir en la playa',
    ]),
    Adivinanza('El tipo de cita que más me emociona', [
      'Una aventura',
      'Una cena',
      'Un plan en casa',
      'Una sorpresa',
    ]),
    Adivinanza('La parte del día en que más te extraño', [
      'En la mañana',
      'En la tarde',
      'En la noche',
      'Todo el día',
    ]),
    Adivinanza('Si fuera un postre, sería', [
      'Un pastel',
      'Un helado',
      'Una galleta',
      'Un flan',
    ]),
    Adivinanza('Cómo me gusta despertar', [
      'Con alarma suave',
      'Con luz del sol',
      'Con un beso',
      'Sin alarma',
    ]),
    Adivinanza('Lo que más me cuesta compartir', [
      'Mi comida',
      'Mi cobija',
      'El control remoto',
      'Mi tiempo a solas',
    ]),
    Adivinanza('El juego de mesa que elegiría', [
      'Cartas',
      'Dados',
      'Uno de preguntas',
      'Uno de estrategia',
    ]),
    Adivinanza('Lo que más me gusta hacer en una videollamada', [
      'Hablar de todo',
      'Ver algo juntos',
      'Jugar',
      'Quedarnos en silencio juntos',
    ]),
    Adivinanza('Si me regalaras flores, preferiría', [
      'Girasoles',
      'Rosas',
      'Margaritas',
      'Una planta en maceta',
    ]),
    Adivinanza('Lo que me gustaría tener en la casita', [
      'Una piscina',
      'Una biblioteca',
      'Un jardín enorme',
      'Un cuarto de juegos',
    ]),
    Adivinanza('El apodo que más me gusta que me digas', [
      'Uno tierno',
      'Uno gracioso',
      'Mi nombre',
      'Uno en otro idioma',
    ]),
    Adivinanza('Cuando viajo siempre olvido', [
      'El cargador',
      'Algo de ropa',
      'El cepillo de dientes',
      'Nunca olvido nada',
    ]),
    Adivinanza('Lo que hago en una fila larga', [
      'Miro el celular',
      'Converso con alguien',
      'Me quejo',
      'Pienso en mis cosas',
    ]),
    Adivinanza('La serie que vería otra vez', [
      'Una de comedia',
      'Una de misterio',
      'Una romántica',
      'Un anime',
    ]),
    Adivinanza('Mi forma favorita de hacer ejercicio', [
      'Caminar',
      'Bailar',
      'Ir al gimnasio',
      'Mejor no',
    ]),
    Adivinanza('La tarea de la casa que hago con gusto', [
      'Cocinar',
      'Ordenar',
      'Lavar la ropa',
      'Regar las plantas',
    ]),
    Adivinanza('Mi snack para ver películas', [
      'Palomitas',
      'Chocolates',
      'Papitas',
      'Fruta',
    ]),
    Adivinanza('Si pudiera hablar con un animal, sería con', [
      'Un gatito',
      'Un perrito',
      'Un delfín',
      'Un búho',
    ]),
    Adivinanza('Mi forma de animarme en un mal día', [
      'Música',
      'Comida',
      'Hablar con alguien',
      'Dormir',
    ]),
    Adivinanza('Mi lugar favorito de la casa', [
      'La cama',
      'El sofá',
      'La cocina',
      'La ventana',
    ]),
    Adivinanza('En una fiesta yo soy quien', [
      'Baila toda la noche',
      'Conversa con todos',
      'Está cerca de la comida',
      'Se quiere ir temprano',
    ]),
    Adivinanza('Mi manera de dormir', [
      'De lado',
      'Boca arriba',
      'Boca abajo',
      'Hecho bolita como gatito',
    ]),
    Adivinanza('Mi bebida para una noche fría', [
      'Chocolate caliente',
      'Té',
      'Café',
      'Sopa',
    ]),
    Adivinanza('El regalo que más me emocionaría hoy', [
      'Una carta',
      'Algo para comer',
      'Algo hecho a mano',
      'Un plan juntos',
    ]),
    Adivinanza('Lo que más me gusta de las fiestas de fin de año', [
      'La comida',
      'La familia',
      'Los regalos',
      'Los fuegos artificiales',
    ]),
    Adivinanza('Si tuviera una tienda, vendería', [
      'Dulces',
      'Plantas',
      'Libros',
      'Ropa',
    ]),
    Adivinanza('Mi forma de demostrar que me gusta alguien', [
      'Le hago bromas',
      'Le cuido',
      'Le escribo mucho',
      'Me da timidez',
    ]),
    Adivinanza('Lo que haría con un millón de pescaditos', [
      'Comprar toda la tienda',
      'Ahorrar',
      'Regalarte algo',
      'Más gatitos',
    ]),
    Adivinanza('El momento en que más me río contigo', [
      'Cuando jugamos',
      'Cuando hablamos tonterías',
      'Cuando nos equivocamos',
      'Cuando vemos algo juntos',
    ]),
    Adivinanza('Mi tipo de libro favorito', [
      'Fantasía',
      'Romance',
      'Misterio',
      'Prefiero no leer',
    ]),
    Adivinanza('Mi comida favorita para un domingo', [
      'Asado o parrilla',
      'Pasta',
      'Algo casero',
      'Lo que pidamos',
    ]),
    Adivinanza('Lo que primero haría si nos viéramos mañana', [
      'Abrazarte',
      'Comer algo rico',
      'Pasear',
      'Dormir juntos',
    ]),
    Adivinanza('Lo que más me gusta de los gatitos de la casita', [
      'Sus caritas',
      'Su ropita',
      'Cuando comen',
      'Cuando duermen',
    ]),
    Adivinanza('Si pudiera ser un personaje, sería', [
      'Un héroe',
      'Un villano simpático',
      'Un mago',
      'El amigo gracioso',
    ]),
    Adivinanza('El sonido que más me relaja', [
      'La lluvia',
      'El mar',
      'Un gatito ronroneando',
      'Tu voz',
    ]),
    Adivinanza('Lo que hago primero cuando llego a casa', [
      'Me cambio de ropa',
      'Como algo',
      'Me tiro a la cama',
      'Te escribo',
    ]),
    Adivinanza('Mi manera de ver el futuro', [
      'Con muchos planes',
      'Día a día',
      'Con ilusión',
      'Con un poco de miedo',
    ]),
    Adivinanza('Mi parte favorita de una película', [
      'El principio',
      'La parte emocionante',
      'El final',
      'Los créditos con escenas extra',
    ]),
    Adivinanza('La cosa que más pierdo', [
      'Las llaves',
      'El celular',
      'Los audífonos',
      'La paciencia',
    ]),
    Adivinanza('Mi tipo de foto favorito', [
      'Selfies',
      'Paisajes',
      'Fotos de comida',
      'Fotos de los dos',
    ]),
    Adivinanza('Mi forma de resolver un problema', [
      'Lo pienso mucho',
      'Pido ayuda',
      'Lo dejo para mañana',
      'Lo hago de una vez',
    ]),
    Adivinanza('Si me perdiera en una ciudad, haría', [
      'Preguntaría',
      'Usaría el GPS',
      'Caminaría sin rumbo',
      'Te llamaría',
    ]),
    Adivinanza('Lo que más me gusta de cocinar', [
      'Probar mientras cocino',
      'Ver el plato listo',
      'Compartirlo',
      'Que cocinen por mí',
    ]),
    Adivinanza('Mi plan ideal de cumpleaños', [
      'Una fiesta',
      'Una cena tranquila',
      'Un viaje',
      'No hacer nada especial',
    ]),
    Adivinanza('La palabra que más uso', ['Amor', 'Ya', 'Literal', 'Obvio']),
    Adivinanza('Lo que me sale mejor', [
      'Cocinar',
      'Hacer reír',
      'Escuchar',
      'Organizar',
    ]),
    Adivinanza('Si fuera un clima, sería', [
      'Un día de sol',
      'Una tarde nublada',
      'Una tormenta',
      'Un arcoíris',
    ]),
    Adivinanza('Lo que guardaría de recuerdo de un viaje', [
      'Una foto',
      'Un imán',
      'Algo de comer',
      'Una piedrita',
    ]),
    Adivinanza('Mi juego favorito de esta app', [
      '¿Quién es más probable?',
      'Adivina mis respuestas',
      'Dibujar y adivinar',
      'La palabra del día',
    ]),
    Adivinanza('Lo que me da más ternura', [
      'Los bebés',
      'Los gatitos',
      'Los abuelitos',
      'Tú',
    ]),
    Adivinanza('Cuando hace calor prefiero', [
      'Helado',
      'Una piscina',
      'Quedarme en casa con ventilador',
      'Salir a pasear',
    ]),
    Adivinanza('La habilidad que me gustaría tener', [
      'Cantar bien',
      'Dibujar bien',
      'Hablar muchos idiomas',
      'Cocinar como chef',
    ]),
    Adivinanza('Mi forma de ahorrar', [
      'La alcancía',
      'Una lista de gastos',
      'No ahorro mucho',
      'Guardo lo que sobra',
    ]),
    Adivinanza('El lugar donde me gustaría vivir', [
      'En la playa',
      'En la montaña',
      'En una ciudad grande',
      'En el campo',
    ]),
    Adivinanza('Lo que me hace sentir más amor', [
      'Que me escuches',
      'Que me abraces',
      'Que me sorprendas',
      'Que me ayudes',
    ]),
    Adivinanza('Mi tipo de película para llorar', [
      'Romántica',
      'De animales',
      'De familia',
      'Ninguna, no lloro',
    ]),
    Adivinanza('Si pudiera cambiar algo de mi rutina', [
      'Dormir más',
      'Hacer más ejercicio',
      'Leer más',
      'Verte más',
    ]),
    Adivinanza('Lo que más me gusta de la noche', [
      'Las estrellas',
      'El silencio',
      'Dormir',
      'Hablar contigo',
    ]),
    Adivinanza('El dulce de mi infancia', [
      'Chupetines',
      'Chicles',
      'Chocolates',
      'Galletas',
    ]),
    Adivinanza('Lo que haría si fuera invisible un día', [
      'Travesuras',
      'Viajar gratis',
      'Espiar a los gatitos',
      'Nada, me daría miedo',
    ]),
    Adivinanza('Mi reacción a una sorpresa', [
      'Lloro',
      'Grito',
      'Me río',
      'Me quedo sin palabras',
    ]),
    Adivinanza('La comida que nunca me cansa', [
      'Pizza',
      'Arroz',
      'Papas',
      'Pan',
    ]),
    Adivinanza('Mi forma de escribir mensajes', [
      'Muchos emojis',
      'Mensajes largos',
      'Audios',
      'Mensajes cortitos',
    ]),
    Adivinanza('Lo que haría en un día de nieve', [
      'Un muñeco de nieve',
      'Guerra de bolas de nieve',
      'Quedarme adentro',
      'Tomar fotos',
    ]),
    Adivinanza('Lo que más me gusta de mi trabajo o estudio', [
      'Aprender',
      'Mis compañeros',
      'Que termine el día',
      'El sueldo o las notas',
    ]),
    Adivinanza('El tipo de abrazo que más me gusta', [
      'Fuerte',
      'Largo',
      'Por la espalda',
      'De sorpresa',
    ]),
    Adivinanza('Lo que llevaría a un picnic', [
      'Sándwiches',
      'Frutas',
      'Postres',
      'Una manta y nada más',
    ]),
    Adivinanza('Si fuera un color, sería', [
      'Azul',
      'Amarillo',
      'Verde',
      'Morado',
    ]),
    Adivinanza('Lo que me pone de mal humor', [
      'Tener hambre',
      'Tener sueño',
      'Que me interrumpan',
      'El tráfico',
    ]),
    Adivinanza('Mi forma de aprender algo nuevo', [
      'Con videos',
      'Leyendo',
      'Practicando',
      'Que alguien me enseñe',
    ]),
    Adivinanza('El recuerdo nuestro que más me gusta', [
      'El primero',
      'Uno gracioso',
      'Uno romántico',
      'Uno de un viaje',
    ]),
    Adivinanza('Si tuviéramos un restaurante, venderíamos', [
      'Comida casera',
      'Postres',
      'Comida rápida',
      'Comida de otro país',
    ]),
    Adivinanza('El momento de la semana que más me gusta', [
      'El viernes en la noche',
      'El sábado',
      'El domingo',
      'El lunes, para empezar',
    ]),
    Adivinanza('Mi personaje favorito de cuentos', [
      'Un príncipe o princesa',
      'Un dragón',
      'Un hada',
      'Un gato con botas',
    ]),
    Adivinanza('Lo que más me gusta de hablar contigo', [
      'Que me escuchas',
      'Que me haces reír',
      'Que aprendo',
      'Que me calmas',
    ]),
    Adivinanza('Lo primero que haría en otro país', [
      'Probar la comida',
      'Tomar fotos',
      'Conocer gente',
      'Dormir del viaje',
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
