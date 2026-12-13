import 'package:cloud_firestore/cloud_firestore.dart';

/// Cómo quedó una letra de un intento.
enum Pista {
  /// Está en la palabra y en ese lugar.
  bien,

  /// Está en la palabra, pero en otro lugar.
  otroLugar,

  /// No está (o ya se contaron todas las que hay).
  noEsta,
}

/// La palabra del día para dos (`couples/{c}/palabras/{día}`): los dos
/// buscan la misma palabra secreta de 5 letras, cada uno con sus 6
/// intentos. Al terminar los dos, ven el tablero del otro.
class PalabraDelDia {
  const PalabraDelDia({
    required this.dia,
    required this.palabra,
    this.intentos = const {},
    this.estado = 'jugando',
    this.cobros = const {},
  });

  static const letras = 5;
  static const maxIntentos = 6;

  /// "yyyy-MM-dd" (el id del documento).
  final String dia;

  /// La palabra secreta, en mayúsculas y sin tildes (la Ñ se queda).
  final String palabra;

  /// Lo que probó cada uno: {uid: ['CASAS', 'GATOS']}.
  final Map<String, List<String>> intentos;

  /// 'jugando' o 'terminada' (cuando terminaron los dos).
  final String estado;

  /// Quién ya cobró sus pescaditos.
  final Map<String, Object?> cobros;

  bool get terminada => estado == 'terminada';

  List<String> de(String uid) => intentos[uid] ?? const [];

  /// ¿[uid] ya la adivinó?
  bool adivino(String uid) => de(uid).contains(palabra);

  /// ¿[uid] ya terminó? (la adivinó o se le acabaron los intentos)
  bool termino(String uid) => adivino(uid) || de(uid).length >= maxIntentos;

  /// ¿Le toca cobrar a [uid]?
  bool puedeCobrar(String uid) => terminada && !cobros.containsKey(uid);

  /// La palabra del [dia] (la misma para todas las parejas).
  static String palabraDe(String dia) {
    final d = DateTime.utc(
      int.parse(dia.substring(0, 4)),
      int.parse(dia.substring(5, 7)),
      int.parse(dia.substring(8, 10)),
    );
    final n = d.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
    // Salta de a 97 (no divide al largo) para que no salgan en orden.
    return lista[(n * 97) % lista.length];
  }

  /// "Árbol" → "ARBOL", "niño" → "NIÑO".
  static String normalizar(String s) {
    const sinTilde = {
      'Á': 'A',
      'É': 'E',
      'Í': 'I',
      'Ó': 'O',
      'Ú': 'U',
      'Ü': 'U',
    };
    return [for (final c in s.trim().toUpperCase().split('')) sinTilde[c] ?? c]
        .join();
  }

  /// ¿[s] sirve como intento? (5 letras, de la A a la Z o Ñ)
  static bool valida(String s) => RegExp(r'^[A-ZÑ]{5}$').hasMatch(s);

  /// Cómo quedó cada letra de [intento] contra [secreta].
  static List<Pista> evaluar(String intento, String secreta) {
    final pistas = List.filled(letras, Pista.noEsta);
    final sobran = <String, int>{};
    for (var i = 0; i < letras; i++) {
      if (intento[i] == secreta[i]) {
        pistas[i] = Pista.bien;
      } else {
        sobran[secreta[i]] = (sobran[secreta[i]] ?? 0) + 1;
      }
    }
    for (var i = 0; i < letras; i++) {
      if (pistas[i] == Pista.bien) continue;
      final quedan = sobran[intento[i]] ?? 0;
      if (quedan > 0) {
        pistas[i] = Pista.otroLugar;
        sobran[intento[i]] = quedan - 1;
      }
    }
    return pistas;
  }

  /// La mejor pista que tuvo cada letra en [probadas] (para el teclado).
  static Map<String, Pista> teclado(List<String> probadas, String secreta) {
    final m = <String, Pista>{};
    for (final p in probadas) {
      final pistas = evaluar(p, secreta);
      for (var i = 0; i < letras; i++) {
        final antes = m[p[i]];
        if (antes == null || pistas[i].index < antes.index) m[p[i]] = pistas[i];
      }
    }
    return m;
  }

  static PalabraDelDia? fromDoc(DocumentSnapshot<Map<String, dynamic>> d) =>
      fromMap(d.id, d.data());

  static PalabraDelDia? fromMap(String dia, Map<String, dynamic>? m) =>
      switch (m) {
        {'palabra': final String p} => PalabraDelDia(
          dia: dia,
          palabra: p,
          intentos: {
            for (final e in ((m['intentos'] as Map?) ?? const {}).entries)
              if (e.key case final String uid)
                uid: [
                  for (final w in (e.value as List?) ?? const [])
                    if (w case final String s) s,
                ],
          },
          estado: (m['estado'] as String?) ?? 'jugando',
          cobros: Map<String, Object?>.of((m['cobros'] as Map?)?.cast() ?? {}),
        ),
        _ => null,
      };

  /// Las palabras secretas (5 letras, sin tildes).
  static const lista = [
    'AMIGO',
    'ARBOL',
    'ARROZ',
    'BESOS',
    'BICHO',
    'BOLSA',
    'BRAZO',
    'BROMA',
    'BRUJA',
    'BUZON',
    'CABRA',
    'CALDO',
    'CALLE',
    'CALMA',
    'CAMPO',
    'CANTO',
    'CARTA',
    'CASAS',
    'CIELO',
    'CIRCO',
    'CLASE',
    'CLAVO',
    'COCHE',
    'COFRE',
    'COMER',
    'COSAS',
    'COSTA',
    'CUEVA',
    'CUERO',
    'DULCE',
    'DISCO',
    'ENERO',
    'ETAPA',
    'FALDA',
    'FAROL',
    'FRESA',
    'FRUTA',
    'FUEGO',
    'GAFAS',
    'GANSO',
    'GATOS',
    'GLOBO',
    'GORRO',
    'GRANO',
    'GRUPO',
    'GUAPO',
    'HIELO',
    'HOJAS',
    'HORNO',
    'HUEVO',
    'HUESO',
    'JABON',
    'JAMON',
    'JARRA',
    'JUEGO',
    'JUGAR',
    'JUNIO',
    'JULIO',
    'LAPIZ',
    'LARGO',
    'LECHE',
    'LENTO',
    'LIBRO',
    'LIMON',
    'LINDO',
    'LLAMA',
    'LLAVE',
    'LUCES',
    'MADRE',
    'MAGIA',
    'MANGO',
    'MAREA',
    'MENTA',
    'MIEDO',
    'MIMOS',
    'MONOS',
    'MUNDO',
    'MUSEO',
    'NADAR',
    'NAVES',
    'NIEVE',
    'NIÑOS',
    'NOCHE',
    'NOTAS',
    'NUBES',
    'NUEVO',
    'OLIVO',
    'OLLAS',
    'OTOÑO',
    'PADRE',
    'PALMA',
    'PANES',
    'PAPEL',
    'PASTA',
    'PATIO',
    'PAUSA',
    'PECES',
    'PELOS',
    'PERLA',
    'PERRO',
    'PIANO',
    'PICAR',
    'PIEZA',
    'PINTA',
    'PIZZA',
    'PLATO',
    'PLAYA',
    'PLAZA',
    'PLUMA',
    'POEMA',
    'POLLO',
    'PRADO',
    'PRIMO',
    'QUESO',
    'RADIO',
    'RAMAS',
    'REINA',
    'RELOJ',
    'RISAS',
    'RITMO',
    'ROBOT',
    'ROCAS',
    'ROSAS',
    'RUIDO',
    'SABER',
    'SABOR',
    'SALSA',
    'SALUD',
    'SELVA',
    'SEÑAL',
    'SIETE',
    'SILLA',
    'SOBRE',
    'SOLAR',
    'SONAR',
    'SUEÑO',
    'SUELO',
    'TACOS',
    'TARDE',
    'TARTA',
    'TECHO',
    'TEMAS',
    'TENIS',
    'TIGRE',
    'TINTA',
    'TORRE',
    'TRIGO',
    'TRONO',
    'TRUCO',
    'UNION',
    'VACAS',
    'VALLE',
    'VAPOR',
    'VASOS',
    'VERDE',
    'VIAJE',
    'VIDAS',
    'VINOS',
    'VISTO',
    'VUELO',
    'YOGUR',
    'ZORRO',
    'ABRIL',
    'ACTOR',
    'AGUAS',
    'ALBUM',
    'ALGAS',
    'ALTAR',
    'ANDAR',
    'ANTES',
    'ARCOS',
    'ARENA',
    'AROMA',
    'ATLAS',
    'AUTOS',
    'AVENA',
    'AVISO',
    'BAHIA',
    'BAILE',
    'BALON',
    'BANCO',
    'BARCO',
    'BARRO',
    'BEBES',
    'BELLO',
    'BINGO',
    'BOLSO',
    'BOMBA',
    'BOTAS',
    'BOTON',
    'BRISA',
    'BUENO',
    'BURRO',
    'CAJAS',
    'CAMAS',
    'CANAL',
    'CAÑON',
    'CARRO',
    'CEBRA',
    'CERCA',
    'CHICA',
    'CHICO',
    'CINTA',
    'CITAS',
    'CLARO',
    'COBRE',
    'CORAL',
    'CORTO',
    'CREMA',
    'CURSO',
    'DADOS',
    'DANZA',
    'DATOS',
    'DEDOS',
    'DESEO',
    'DUCHA',
    'FELIZ',
    'FIDEO',
    'FINAL',
    'FIRMA',
    'FLAMA',
    'FLOTA',
    'FOTOS',
    'FRENO',
    'GENTE',
    'GIRAR',
    'GOTAS',
    'GRITO',
    'GUIÑO',
    'HACER',
    'HEROE',
    'HILOS',
    'HONGO',
    'HOTEL',
    'IDEAL',
    'IDEAS',
    'IGUAL',
    'LAGOS',
    'LAZOS',
    'LEJOS',
    'LEONA',
    'LINCE',
    'LISTO',
    'LUCHA',
    'MAGOS',
    'MAMUT',
    'MANOS',
    'MANTA',
    'MARCO',
    'MARES',
    'MEDIA',
    'MELON',
    'METRO',
    'MIRAR',
    'MORAS',
    'MOTOR',
    'NARIZ',
    'NIDOS',
    'NORTE',
    'NUEVE',
    'OCASO',
    'OESTE',
    'ORDEN',
    'OREJA',
    'ORUGA',
    'PALOS',
    'PANDA',
    'PARAR',
    'PASAR',
    'PASOS',
    'PATAS',
    'PEINE',
    'PINOS',
    'PISTA',
    'PODER',
    'POLAR',
    'PRISA',
    'REGAR',
    'REMOS',
    'RISCO',
    'RIZOS',
    'RODAR',
    'RUBIO',
    'RUEDA',
    'RUMBO',
    'SECAR',
    'SEÑOR',
    'SIGLO',
    'SOPAS',
    'SUAVE',
    'SUDOR',
    'SUMAR',
    'TAZAS',
    'TOCAR',
    'TORTA',
    'TURNO',
    'VELAS',
    'VENUS',
    'VERSO',
    'VISTA',
    'VOLAR',
    'YEMAS',
    'ZONAS',
  ];
}
