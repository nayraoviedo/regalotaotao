import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taotao/models/casita.dart';
import 'package:taotao/models/mas_juegos.dart';
import 'package:taotao/screens/juegos_juntos/cuatro_screen.dart';
import 'package:taotao/screens/juegos_juntos/escondidas_screen.dart';
import 'package:taotao/screens/juegos_juntos/juegos_juntos_screen.dart';
import 'package:taotao/screens/juegos_juntos/rapido_screen.dart';

void main() {
  group('Responde rápido', () {
    test('las categorías no se repiten y hay bastantes', () {
      final l = Rapido.categoriasTodas;
      expect(l.toSet().length, l.length);
      expect(l.length, greaterThanOrEqualTo(100));
    });

    test('cuentan igual con o sin tildes, artículos y plural', () {
      expect(Rapido.iguales('Los gatos', 'gato'), isTrue);
      expect(Rapido.iguales('Plátano', 'platanos'), isTrue);
      expect(Rapido.iguales('  la FRESA ', 'fresas'), isTrue);
      expect(Rapido.iguales('limón', 'limones'), isTrue);
      expect(Rapido.iguales('manzana', 'pera'), isFalse);
      expect(Rapido.iguales('', ''), isFalse);
    });

    test('elige 5 distintas y evita las recientes', () {
      final r = math.Random(3);
      final c = Rapido.elegir(r);
      expect(c.toSet().length, Rapido.rondas);
      final recientes = List.generate(90, (i) => i);
      final otra = Rapido.elegir(r, recientes);
      expect(otra.every((i) => i >= 90), isTrue);
    });

    test('cuenta las coincidencias', () {
      const p = Rapido(
        id: 'r',
        por: 'a',
        categorias: [0, 1, 2, 3, 4],
        respuestas: {
          'a': ['fresa', 'sofá', 'Michi', '', 'Japón'],
          'b': ['Fresas', 'cama', 'michi', '', 'japon'],
        },
        estado: 'terminada',
      );
      expect(p.coincidencias(), [true, false, true, false, true]);
      expect(p.puntos, 3);
    });

    Future<(List<List<int>>, List<List<String>>)> abrir(
      WidgetTester t,
      List<Rapido> partidas,
    ) async {
      final nuevas = <List<int>>[];
      final respuestas = <List<String>>[];
      await t.pumpWidget(
        MaterialApp(
          home: RapidoView(
            partidas: partidas,
            yo: 'a',
            pareja: 'Xixi',
            onNueva: (c) async {
              nuevas.add(c);
              return 'nueva';
            },
            onResponder: (p, r) async => respuestas.add(r),
          ),
        ),
      );
      return (nuevas, respuestas);
    }

    testWidgets('jugar: 10 segundos por categoría', (t) async {
      final (nuevas, respuestas) = await abrir(t, const []);
      await t.tap(find.byKey(const Key('rapido-nueva')));
      await t.pump();
      expect(nuevas.single.length, 5);
      expect(find.text('1 de 5'), findsOne);
      await t.enterText(find.byKey(const Key('rapido-campo')), 'Fresa');
      await t.tap(find.byKey(const Key('rapido-siguiente')));
      await t.pump();
      expect(find.text('2 de 5'), findsOne);
      // Si se acaba el tiempo, pasa sola a la siguiente.
      await t.pump(const Duration(seconds: 11));
      expect(find.text('3 de 5'), findsOne);
      for (var i = 0; i < 3; i++) {
        await t.enterText(find.byKey(const Key('rapido-campo')), 'x$i');
        await t.tap(find.byKey(const Key('rapido-siguiente')));
        await t.pump();
      }
      expect(respuestas.single, ['Fresa', '', 'x0', 'x1', 'x2']);
    });

    testWidgets('te toca cuando tu pareja ya respondió', (t) async {
      await abrir(t, const [
        Rapido(
          id: 'r',
          por: 'b',
          categorias: [0, 1, 2, 3, 4],
          respuestas: {
            'b': ['a', 'b', 'c', 'd', 'e'],
          },
        ),
      ]);
      expect(find.text('¡Xixi ya respondió! Te toca'), findsOne);
      // Sus respuestas no se ven.
      expect(find.textContaining('Xixi: a'), findsNothing);
    });

    testWidgets('el resultado muestra lo de los dos', (t) async {
      await abrir(t, const [
        Rapido(
          id: 'r',
          por: 'b',
          categorias: [0, 1, 2, 3, 4],
          respuestas: {
            'b': ['fresa', 'sofá', 'a', 'b', 'c'],
            'a': ['Fresa', 'cama', 'x', 'y', 'z'],
          },
          estado: 'terminada',
        ),
      ]);
      expect(find.text('Coincidieron en 1 de 5'), findsOne);
      expect(find.text('Xixi: sofá'), findsOne);
      expect(find.text('¡IGUALES!'), findsOne);
    });
  });

  group('Cuatro en línea', () {
    test('se arma el tablero desde abajo', () {
      final t = Cuatro.tableroDe([3, 3, 4]);
      expect(t[0][3], 1);
      expect(t[1][3], 2);
      expect(t[0][4], 1);
    });

    test('gana con cuatro de lado, de arriba abajo o en diagonal', () {
      const p = Cuatro(id: 'c', por: 'a', jugadas: [0, 0, 1, 1, 2, 2]);
      expect(p.teToca('a'), isTrue);
      final (j, fin, ganador) = p.jugar('a', 3);
      expect(j, [0, 0, 1, 1, 2, 2, 3]);
      expect(fin, isTrue);
      expect(ganador, 'a');
      // De arriba abajo.
      expect(
        Cuatro.linea(Cuatro.tableroDe([0, 1, 0, 1, 0, 1, 0]), 1),
        hasLength(4),
      );
      // En diagonal: a en (0,0) (1,1) (2,2) (3,3).
      final diag = [0, 1, 1, 2, 2, 3, 2, 3, 3, 6, 3];
      expect(Cuatro.linea(Cuatro.tableroDe(diag), 1), isNotNull);
      // Sin línea todavía.
      expect(Cuatro.linea(Cuatro.tableroDe([0, 1, 2]), 1), isNull);
    });

    test('una columna llena no admite más', () {
      const p = Cuatro(id: 'c', por: 'a', jugadas: [0, 0, 0, 0, 0, 0]);
      expect(p.cabe(0), isFalse);
      expect(p.cabe(1), isTrue);
    });

    test('marcador', () {
      const l = [
        Cuatro(id: '1', por: 'a', estado: 'terminada', ganador: 'a'),
        Cuatro(id: '2', por: 'a', estado: 'terminada', ganador: 'b'),
        Cuatro(id: '3', por: 'a', estado: 'terminada'),
        Cuatro(id: '4', por: 'a'),
      ];
      expect(Cuatro.marcador(l, 'a'), (1, 1, 1));
    });

    Future<List<int>> abrir(WidgetTester t, List<Cuatro> partidas) async {
      final jugadas = <int>[];
      await t.pumpWidget(
        MaterialApp(
          home: CuatroView(
            partidas: partidas,
            yo: 'a',
            pareja: 'Xixi',
            onNueva: () async {},
            onJugar: (p, c) async => jugadas.add(c),
          ),
        ),
      );
      return jugadas;
    }

    testWidgets('tocar una columna cuando te toca', (t) async {
      final jugadas = await abrir(t, const [
        Cuatro(id: 'c', por: 'b', jugadas: [3]),
      ]);
      expect(find.text('¡Te toca!'), findsOne);
      await t.tap(find.byKey(const Key('cuatro-col-2')));
      await t.pump();
      expect(jugadas, [2]);
    });

    testWidgets('no se puede jugar en el turno del otro', (t) async {
      final jugadas = await abrir(t, const [
        Cuatro(id: 'c', por: 'a', jugadas: [3]),
      ]);
      expect(find.text('Le toca a Xixi'), findsOne);
      await t.tap(find.byKey(const Key('cuatro-col-2')));
      await t.pump();
      expect(jugadas, isEmpty);
    });

    testWidgets('al ganar se ve quién ganó', (t) async {
      await abrir(t, const [
        Cuatro(
          id: 'c',
          por: 'b',
          jugadas: [0, 0, 1, 1, 2, 2, 3],
          estado: 'terminada',
          ganador: 'b',
        ),
      ]);
      expect(find.text('¡Ganó Xixi!'), findsOne);
      await t.scrollUntilVisible(find.text('Otra partida'), 200);
      expect(find.text('Otra partida'), findsOne);
    });
  });

  group('Escondidas', () {
    test('los escondites son cosas de la tienda', () {
      expect(Escondidas.escondites, hasLength(9));
      for (final e in Escondidas.escondites) {
        expect(Catalogo.porId(e.cosa), isNotNull, reason: e.cosa);
      }
    });

    test('pistas de frío o caliente', () {
      const p = Escondidas(id: 'e', por: 'a', escondite: 4, bebe: 'calico');
      expect(p.pista(4), '¡Aquí está!');
      expect(p.pista(1), startsWith('¡Caliente!'));
      expect(p.pista(0), 'Tibio…');
      const q = Escondidas(id: 'e', por: 'a', escondite: 0, bebe: 'calico');
      expect(q.pista(8), 'Frío, frío');
    });

    Future<(List<(int, String)>, List<int>)> abrir(
      WidgetTester t,
      List<Escondidas> partidas,
    ) async {
      final escondidos = <(int, String)>[];
      final buscados = <int>[];
      await t.pumpWidget(
        MaterialApp(
          home: EscondidasView(
            partidas: partidas,
            yo: 'a',
            pareja: 'Xixi',
            onEsconder: (l, b) async => escondidos.add((l, b)),
            onBuscar: (p, l) async => buscados.add(l),
          ),
        ),
      );
      return (escondidos, buscados);
    }

    testWidgets('esconder al gatito', (t) async {
      final (escondidos, _) = await abrir(t, const []);
      await t.tap(find.byKey(const Key('escondidas-esconder')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('escondidas-bebe-siames')));
      await t.scrollUntilVisible(
        find.byKey(const Key('escondidas-lugar-7')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.ensureVisible(find.byKey(const Key('escondidas-lugar-7')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('escondidas-lugar-7')));
      await t.pump();
      final listo = find.byKey(const Key('escondidas-listo'));
      await t.scrollUntilVisible(
        listo,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Esconderlo en la tina'), findsOne);
      await t.tap(listo);
      await t.pumpAndSettle();
      expect(escondidos.single, (7, 'siames'));
    });

    testWidgets('buscar: da pistas y no deja repetir', (t) async {
      final (_, buscados) = await abrir(t, const [
        Escondidas(
          id: 'e',
          por: 'b',
          escondite: 4,
          bebe: 'calico',
          intentos: [0],
        ),
      ]);
      expect(find.text('Xixi escondió a un gatito bebé'), findsOne);
      expect(find.text('Tibio…'), findsOne);
      await t.tap(find.byKey(const Key('escondidas-lugar-0')));
      await t.tap(find.byKey(const Key('escondidas-lugar-1')));
      await t.pump();
      expect(buscados, [1]);
    });

    testWidgets('al terminar se ve dónde estaba', (t) async {
      await abrir(t, const [
        Escondidas(
          id: 'e',
          por: 'a',
          escondite: 2,
          bebe: 'calico',
          intentos: [0, 1, 4],
          estado: 'terminada',
        ),
      ]);
      expect(find.text('¡Xixi no lo encontró!'), findsOne);
      await t.scrollUntilVisible(
        find.byKey(const Key('escondidas-marcador')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Gatitos encontrados: tú 0 · Xixi 0'), findsOne);
    });
  });

  testWidgets('la lista de juegos avisa cuando te toca', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: JuegosJuntosVista(
            uid: 'a',
            partnerName: 'Xixi',
            partnerUid: 'b',
            rapido: const Rapido(
              id: 'r',
              por: 'b',
              categorias: [0, 1, 2, 3, 4],
              respuestas: {
                'b': ['a', 'b', 'c', 'd', 'e'],
              },
            ),
            cuatro: const Cuatro(id: 'c', por: 'b', jugadas: [3]),
            escondidas: const Escondidas(
              id: 'e',
              por: 'b',
              escondite: 1,
              bebe: 'calico',
            ),
            onRapido: () {},
            onCuatro: () {},
            onEscondidas: () {},
            onDibujo: () {},
            onTelefono: () {},
            onMemorama: () {},
            onRompecabezas: () {},
            onSudoku: () {},
            onFotos: () {},
          ),
        ),
      ),
    );
    expect(
      find.text('¡Xixi ya respondió! Te toca: ¿escriben lo mismo?'),
      findsOne,
    );
    await t.scrollUntilVisible(find.text('¡A buscar!'), 200);
    expect(find.text('Xixi ya jugó. ¡Te toca!'), findsOne);
  });
}
