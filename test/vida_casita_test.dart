import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taotao/models/app_user.dart';
import 'package:taotao/models/casita.dart';
import 'package:taotao/models/note.dart';
import 'package:taotao/screens/casita/casita_screen.dart';
import 'package:taotao/screens/casita/cuarto.dart';
import 'package:taotao/screens/casita/vida_casita.dart';

final me = AppUser(uid: 'a', name: 'nayra', pairCode: '');
final partner = AppUser(uid: 'b', name: 'Xixi', pairCode: '');

Note nota(int i, [String de = 'a']) =>
    Note(id: 'n$i', authorId: de, text: 'nota $i', color: 'celeste');

Widget casita(
  EstadoCasita estado, {
  Cuarto cuarto = Cuarto.sala,
  DateTime? hoy,
  List<Note> notas = const [],
  VoidCallback? onVerNotas,
  Future<Comidita?> Function(Mascota)? onDarDeComer,
}) => MaterialApp(
  home: CasitaView(
    estado: estado,
    movimientos: const [],
    me: me,
    partner: partner,
    onComprar: (c, g, {compraId}) async {},
    onPoner: (l, c) async {},
    onVestir: (g, p, c) async {},
    notasRefri: Stream.value(notas),
    onVerNotas: onVerNotas ?? () {},
    onEscribirNota: () async {},
    onDarDeComer: onDarDeComer ?? (m) async => null,
    onRepisa: () {},
    cuartoInicial: cuarto,
    hoy: hoy ?? DateTime(2026, 12, 17, 10),
  ),
);

Future<void> verTodo(WidgetTester t, Finder f) async {
  await t.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first);
  await t.pumpAndSettle();
}

void main() {
  group('Notas en el refri', () {
    test('se lee el título, el texto o los pendientes', () {
      expect(textoDeNota(nota(1)), 'nota 1');
      expect(
        textoDeNota(Note(id: 'x', authorId: 'a', text: 'abc', title: 'Hola')),
        'Hola',
      );
      expect(
        textoDeNota(
          Note(
            id: 'l',
            authorId: 'a',
            text: '',
            items: const [ItemDeLista('Pan'), ItemDeLista('Leche')],
          ),
        ),
        '• Pan\n• Leche',
      );
    });

    testWidgets('las notas de los dos se ven en el refri de la cocina', (
      t,
    ) async {
      var abiertas = 0;
      await t.binding.setSurfaceSize(const Size(400, 1600));
      await t.pumpWidget(
        casita(
          EstadoCasita.fromMap({
            'tenemos': ['cuarto_cocina'],
          }),
          cuarto: Cuarto.cocina,
          notas: [for (var i = 0; i < 8; i++) nota(i, i.isEven ? 'a' : 'b')],
          onVerNotas: () => abiertas++,
        ),
      );
      await t.pump();
      await verTodo(t, find.byKey(const Key('refri-ver-todas')));
      // Se pegan las 6 más nuevas.
      expect(find.text('nota 5'), findsOne);
      expect(find.text('nota 6'), findsNothing);
      expect(find.text('— Xixi'), findsWidgets);
      expect(find.text('Ver las 8 notas'), findsOne);
      await t.ensureVisible(find.text('nota 1'));
      await t.pumpAndSettle();
      await t.tap(find.text('nota 1'));
      expect(abiertas, 1);
    });

    testWidgets('tocar el refri abre las notas', (t) async {
      await t.binding.setSurfaceSize(const Size(400, 1600));
      await t.pumpWidget(
        casita(
          EstadoCasita.fromMap({
            'tenemos': ['cuarto_cocina'],
          }),
          cuarto: Cuarto.cocina,
          notas: [nota(1, 'b')],
        ),
      );
      await t.pump();
      final cuarto = find.byType(CuartoVivo).first;
      final r = t.getRect(cuarto);
      // El refri está en (4..20, 18..64) del dibujo de 80×104.
      await t.tapAt(
        Offset(r.left + r.width * 12 / 80, r.top + r.height * 40 / 104),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const Key('refri-cambiar')), findsOne);
      expect(find.text('nota 1'), findsWidgets);
    });
  });

  group('Pecera y pajarito', () {
    final hoy = DateTime(2026, 12, 17, 10);

    test('comen una vez al día y llevan la racha', () {
      var c = Comidita.nada;
      c = c.darDeComer('a', DateTime(2026, 12, 15))!;
      expect((c.dias, c.racha), (1, 1));
      expect(c.darDeComer('b', DateTime(2026, 12, 15, 20)), isNull);
      c = c.darDeComer('b', DateTime(2026, 12, 16))!;
      expect((c.dias, c.racha, c.por), (2, 2, 'b'));
      // Un día sin comer: la racha vuelve a empezar.
      c = c.darDeComer('a', DateTime(2026, 12, 18))!;
      expect((c.dias, c.racha), (3, 1));
      expect(c.nivel, 1);
      expect(c.faltan, 4);
    });

    test('se leen del estado', () {
      final e = EstadoCasita.fromMap({
        'mascotas': {
          'pecera': {'dia': '2026-12-17', 'dias': 7, 'racha': 3, 'por': 'b'},
          'ultima': {'que': 'pecera', 'por': 'b', 'dia': '2026-12-17'},
        },
      });
      expect(e.comidita(Mascota.pecera).nivel, 2);
      expect(e.comidita(Mascota.pecera).comioHoy(hoy), isTrue);
      expect(e.comidita(Mascota.pajarito).dias, 0);
      expect(e.ultimaComida?.que, Mascota.pecera);
    });

    testWidgets('darle de comer al pajarito de la sala', (t) async {
      Mascota? comio;
      await t.binding.setSurfaceSize(const Size(400, 1600));
      await t.pumpWidget(
        casita(
          EstadoCasita.fromMap({
            'tenemos': ['pajarito_azul'],
            'puestos': {'pajarito': 'pajarito_azul'},
          }),
          onDarDeComer: (m) async {
            comio = m;
            return Comidita.nada.darDeComer('a', hoy);
          },
        ),
      );
      await t.pump();
      expect(find.byKey(const Key('mascota-pecera')), findsNothing);
      await verTodo(t, find.byKey(const Key('dar-de-comer-pajarito')));
      expect(find.text('Pajarito tímido'), findsOne);
      await t.tap(find.byKey(const Key('dar-de-comer-pajarito')));
      await t.pump();
      expect(comio, Mascota.pajarito);
      await t.pump(const Duration(seconds: 3));
    });
  });

  group('Juguetes', () {
    test('solo los que tienen puestos en ese cuarto', () {
      final e = EstadoCasita.fromMap({
        'tenemos': ['cuarto_juegos', 'ratoncitos', 'tobogan'],
        'puestos': {'juguetes': 'ratoncitos', 'torre': 'tobogan'},
      });
      expect(juguetesEn(e, Cuarto.juegos).map((c) => c.id), [
        'tobogan',
        'ratoncitos',
      ]);
      expect(juguetesEn(e, Cuarto.sala), isEmpty);
      for (final id in juguetesQueSeUsan.keys) {
        expect(Catalogo.porId(id), isNotNull, reason: id);
      }
    });

    testWidgets('jugar con los ratoncitos', (t) async {
      await t.binding.setSurfaceSize(const Size(400, 1600));
      await t.pumpWidget(
        casita(
          EstadoCasita.fromMap({
            'tenemos': ['cuarto_juegos', 'ratoncitos'],
            'puestos': {'juguetes': 'ratoncitos'},
          }),
          cuarto: Cuarto.juegos,
        ),
      );
      await t.pump();
      await verTodo(t, find.byKey(const Key('jugar-juguetes')));
      await t.tap(find.byKey(const Key('jugar-juguetes')));
      await t.pump();
      expect(find.text('¡El naranja persigue a los ratoncitos!'), findsOne);
      await t.pump(const Duration(seconds: 3));
    });
  });

  group('Ventanas y terraza', () {
    test('la ventana cambia con la hora', () {
      const e = EstadoCasita.vacio;
      expect(
        e.capas(
          Cuarto.sala,
          true,
          Momento.dia,
          0,
          false,
          DateTime(2026, 1, 1, 10),
        ),
        contains('assets/casita/ventana_simple.png'),
      );
      expect(
        e.capas(
          Cuarto.sala,
          true,
          Momento.noche,
          0,
          false,
          DateTime(2026, 1, 1, 23),
        ),
        contains('assets/casita/ventana_simple_noche.png'),
      );
      expect(
        e.capas(
          Cuarto.sala,
          true,
          Momento.dia,
          0,
          false,
          DateTime(2026, 1, 1, 6),
        ),
        contains('assets/casita/ventana_simple_amanecer.png'),
      );
      for (final c in Catalogo.de(Lugar.ventana)) {
        for (final h in ['amanecer', 'atardecer', 'noche']) {
          expect(
            File('assets/casita/${c.id}_$h.png').existsSync(),
            isTrue,
            reason: '${c.id}_$h',
          );
        }
      }
    });

    test('la terraza tiene su cielo y ahí ven las estrellas', () {
      final e = EstadoCasita.fromMap({
        'tenemos': ['cuarto_jardin', 'cuarto_terraza'],
      });
      final noche = DateTime(2026, 1, 1, 21, 10);
      expect(
        e.capas(Cuarto.terraza, true, Momento.noche, 0, false, noche).first,
        'assets/casita/cielo_terraza_noche.png',
      );
      expect(e.escena(noche), Escena.estrellas);
      expect(e.cuartoDe(Escena.estrellas), Cuarto.terraza);
      // Sin terraza, siguen en el jardín.
      final soloJardin = EstadoCasita.fromMap({
        'tenemos': ['cuarto_jardin'],
      });
      expect(soloJardin.cuartoDe(Escena.estrellas), Cuarto.jardin);
      for (final c in Catalogo.cosas.where(
        (c) => c.lugar?.cuarto == Cuarto.terraza,
      )) {
        expect(File('assets/casita/${c.id}.png').existsSync(), isTrue);
      }
    });
  });

  group('Premios y colecciones', () {
    test('las colecciones son las mismas que en las reglas', () {
      final reglas = File('firestore.rules').readAsStringSync();
      for (final c in Coleccion.values) {
        final lista = c.cosas.map((id) => "'$id'").join(',\\s*');
        expect(
          RegExp("'${c.name}': \\[$lista\\]").hasMatch(reglas),
          isTrue,
          reason: c.name,
        );
        for (final id in c.cosas) {
          expect(Catalogo.porId(id), isNotNull, reason: id);
        }
      }
    });

    test('una colección está completa cuando tienen todo', () {
      final c = Coleccion.banda;
      expect(c.completa({'piano', 'bateria'}), isFalse);
      expect(c.cuantasTienen({'piano', 'bateria'}), 2);
      expect(c.completa({'piano', 'bateria', 'arpa', 'sofa_azul'}), isTrue);
    });

    test('los premios se ganan con lo que hacen', () {
      final e = EstadoCasita.fromMap({
        'tenemos': ['piano', 'bateria', 'arpa', 'bebe_calico'],
        'libro': {
          'ramen': {'veces': 3, 'primera': 1, 'ultima': 2},
        },
      });
      final premios = {for (final p in Premio.de(e, diasJuntos: 120)) p.id: p};
      expect(premios['primera_receta']!.ganado, isTrue);
      expect(premios['cocina_50']!.tienen, 3);
      expect(premios['bebe']!.ganado, isTrue);
      expect(premios['coleccion']!.ganado, isTrue);
      expect(premios['dias_100']!.ganado, isTrue);
      expect(premios['aniversario']!.ganado, isFalse);
      expect(Premio.de(e).any((p) => p.id == 'dias_100'), isFalse);
    });

    testWidgets('cobrar una colección completa', (t) async {
      Coleccion? cobrada;
      await t.binding.setSurfaceSize(const Size(400, 2400));
      await t.pumpWidget(
        MaterialApp(
          home: RepisaView(
            estado: EstadoCasita.fromMap({
              'tenemos': ['piano', 'bateria', 'arpa', 'pajarito_azul'],
            }),
            cobradas: const {Coleccion.peceras},
            onCobrar: (c) async {
              cobrada = c;
              return Coleccion.premio;
            },
          ),
        ),
      );
      expect(find.byKey(const Key('cobrar-pajaritos')), findsNothing);
      await t.tap(find.byKey(const Key('cobrar-banda')));
      await t.pump();
      expect(cobrada, Coleccion.banda);
      expect(find.textContaining('¡Completaron «La banda'), findsOne);
    });
  });
}
