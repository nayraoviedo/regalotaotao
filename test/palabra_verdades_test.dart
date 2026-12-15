import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taotao/models/palabra.dart';
import 'package:taotao/models/verdades.dart';
import 'package:taotao/screens/juegos_juntos/juegos_juntos_screen.dart';
import 'package:taotao/screens/juegos_juntos/palabra_screen.dart';
import 'package:taotao/screens/juegos_juntos/verdades_screen.dart';

void main() {
  group('La palabra del día', () {
    test('todas las palabras tienen 5 letras y no se repiten', () {
      for (final w in PalabraDelDia.lista) {
        expect(PalabraDelDia.valida(w), isTrue, reason: w);
      }
      expect(PalabraDelDia.lista.toSet().length, PalabraDelDia.lista.length);
      expect(PalabraDelDia.lista.length, greaterThan(250));
    });

    test('cada día una palabra, la misma para todos', () {
      final hoy = PalabraDelDia.palabraDe('2026-12-13');
      expect(PalabraDelDia.palabraDe('2026-12-13'), hoy);
      final semana = {
        for (var d = 1; d <= 30; d++)
          PalabraDelDia.palabraDe('2026-11-${d.toString().padLeft(2, '0')}'),
      };
      expect(semana.length, 30);
    });

    test('se escribe sin tildes y con Ñ', () {
      expect(PalabraDelDia.normalizar(' Árbol '), 'ARBOL');
      expect(PalabraDelDia.normalizar('niños'), 'NIÑOS');
      expect(PalabraDelDia.valida('NIÑOS'), isTrue);
      expect(PalabraDelDia.valida('GATO'), isFalse);
      expect(PalabraDelDia.valida('GAT0S'), isFalse);
    });

    test('las pistas cuentan bien las letras repetidas', () {
      const b = Pista.bien, o = Pista.otroLugar, n = Pista.noEsta;
      expect(PalabraDelDia.evaluar('GATOS', 'GATOS'), [b, b, b, b, b]);
      expect(PalabraDelDia.evaluar('SOGAT', 'GATOS'), [o, o, o, o, o]);
      // En PASTA hay dos A: solo cuentan esas dos.
      expect(PalabraDelDia.evaluar('AAAAA', 'PASTA'), [n, b, n, n, b]);
      // Una sola O en GATOS: la segunda O no cuenta.
      expect(PalabraDelDia.evaluar('OOXXX', 'GATOS'), [o, n, n, n, n]);
      expect(PalabraDelDia.evaluar('LOBOS', 'GATOS'), [n, n, n, b, b]);
      expect(PalabraDelDia.evaluar('OXXXX', 'GATOS'), [o, n, n, n, n]);
      final t = PalabraDelDia.teclado(['MIMOS', 'GANSO'], 'GATOS');
      expect(t['G'], b);
      expect(t['O'], b);
      expect(t['M'], n);
      // Una letra que solo estuvo en otro lugar queda amarilla.
      expect(PalabraDelDia.teclado(['SOGAT'], 'GATOS')['S'], o);
    });

    test('quién terminó y quién adivinó', () {
      const p = PalabraDelDia(
        dia: '2026-12-13',
        palabra: 'GATOS',
        intentos: {
          'a': ['MIMOS', 'GATOS'],
          'b': ['AAAAA', 'AAAAA', 'AAAAA', 'AAAAA', 'AAAAA', 'AAAAA'],
          'c': ['NUBES'],
        },
      );
      expect(p.adivino('a'), isTrue);
      expect(p.termino('a'), isTrue);
      expect(p.adivino('b'), isFalse);
      expect(p.termino('b'), isTrue);
      expect(p.termino('c'), isFalse);
      final leida = PalabraDelDia.fromMap('2026-12-13', {
        'palabra': 'GATOS',
        'intentos': {
          'a': ['MIMOS'],
        },
        'estado': 'jugando',
      })!;
      expect(leida.de('a'), ['MIMOS']);
      expect(PalabraDelDia.fromMap('x', const {}), isNull);
    });

    Future<List<String>> jugar(
      WidgetTester t,
      PalabraDelDia p, {
      String? parejaUid = 'b',
    }) async {
      final probadas = <String>[];
      await t.binding.setSurfaceSize(const Size(400, 900));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(
        MaterialApp(
          home: PalabraView(
            partida: p,
            yo: 'a',
            parejaUid: parejaUid,
            pareja: 'Xixi',
            onIntentar: (w) async => probadas.add(w),
          ),
        ),
      );
      return probadas;
    }

    Future<void> escribir(WidgetTester t, String w) async {
      for (final c in w.split('')) {
        await t.tap(find.byKey(Key('tecla-$c')));
      }
      await t.pump();
    }

    testWidgets('escribir con el teclado y probar', (t) async {
      final probadas = await jugar(
        t,
        const PalabraDelDia(dia: '2026-12-13', palabra: 'GATOS'),
      );
      expect(find.text('Xixi todavía no juega.'), findsOne);
      await escribir(t, 'NIÑ');
      await t.tap(find.byKey(const Key('tecla-enviar')));
      await t.pump();
      expect(find.text('Faltan letras: son 5.'), findsOne);
      await escribir(t, 'OX');
      await t.tap(find.byKey(const Key('tecla-⌫')));
      await escribir(t, 'S');
      await t.tap(find.byKey(const Key('tecla-enviar')));
      await t.pump();
      expect(probadas, ['NIÑOS']);
    });

    testWidgets('el botón de ayuda explica los colores', (t) async {
      await jugar(t, const PalabraDelDia(dia: '2026-12-13', palabra: 'GATOS'));
      expect(find.byKey(const Key('palabra-como-se-juega')), findsOne);
      await t.tap(find.byKey(const Key('palabra-ayuda')));
      await t.pumpAndSettle();
      expect(find.text('¿Cómo se juega?'), findsOne);
      expect(
        find.text('Azul: la G está en la palabra y en ese mismo lugar.'),
        findsOne,
      );
      await t.ensureVisible(find.text('¡Entendido!'));
      await t.pumpAndSettle();
      await t.tap(find.text('¡Entendido!'));
      await t.pumpAndSettle();
      expect(find.byType(AyudaPalabra), findsNothing);
    });

    testWidgets('mientras juegas, de tu pareja solo ves los colores', (
      t,
    ) async {
      await jugar(
        t,
        const PalabraDelDia(
          dia: '2026-12-13',
          palabra: 'GATOS',
          intentos: {
            'b': ['MIMOS', 'GATOS'],
          },
        ),
      );
      expect(find.text('Xixi ya la adivinó en 2 intentos.'), findsOne);
      expect(find.text('Sus letras se ven cuando termines.'), findsOne);
      // En el tablero de la pareja no se ven sus letras.
      expect(
        find.descendant(
          of: find.byType(Tablero).last,
          matching: find.text('G'),
        ),
        findsNothing,
      );
    });

    testWidgets('al terminar se ve el resultado y el tablero de la pareja', (
      t,
    ) async {
      await jugar(
        t,
        const PalabraDelDia(
          dia: '2026-12-13',
          palabra: 'GATOS',
          estado: 'terminada',
          intentos: {
            'a': ['MIMOS', 'PATOS', 'GATOS'],
            'b': ['NUBES', 'GATOS'],
          },
        ),
      );
      expect(find.text('¡La adivinaste en 3 intentos!'), findsOne);
      expect(find.byType(Teclado), findsNothing);
      expect(find.text('N'), findsOne);
    });

    testWidgets('si no salió, dice cuál era', (t) async {
      await jugar(
        t,
        PalabraDelDia(
          dia: '2026-12-13',
          palabra: 'GATOS',
          intentos: {'a': List.filled(6, 'NUBES')},
        ),
      );
      expect(find.text('Esta vez no salió. La palabra era GATOS.'), findsOne);
    });
  });

  group('Dos verdades y una mentira', () {
    Verdades v({
      String de = 'b',
      String estado = 'esperando',
      int? respuesta,
      String id = 'v1',
    }) => Verdades(
      id: id,
      de: de,
      frases: const ['Me gusta el mango', 'Nunca vi la nieve', 'Tengo un gato'],
      mentira: 1,
      estado: estado,
      respuesta: respuesta,
    );

    test('el marcador cuenta quién descubrió cada mentira', () {
      final (mias, suyas) = Verdades.marcador([
        v(de: 'b', estado: 'terminada', respuesta: 1),
        v(de: 'b', estado: 'terminada', respuesta: 0),
        v(de: 'a', estado: 'terminada', respuesta: 1),
        v(de: 'a'),
      ], 'a');
      expect(mias, 1);
      expect(suyas, 1);
      expect(
        Verdades.fromMap('x', {
          'de': 'a',
          'frases': ['1', '2'],
          'mentira': 0,
        }),
        isNull,
      );
    });

    Future<(List<(List<String>, int)>, List<int>)> abrir(
      WidgetTester t,
      List<Verdades> partidas,
    ) async {
      final escritas = <(List<String>, int)>[];
      final adivinadas = <int>[];
      await t.binding.setSurfaceSize(const Size(400, 1000));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(
        MaterialApp(
          home: VerdadesView(
            partidas: partidas,
            yo: 'a',
            pareja: 'Xixi',
            onEscribir: (f, m) async => escritas.add((f, m)),
            onAdivinar: (p, c) async => adivinadas.add(c),
          ),
        ),
      );
      return (escritas, adivinadas);
    }

    testWidgets('escribir las tuyas', (t) async {
      final (escritas, _) = await abrir(t, const []);
      await t.tap(find.byKey(const Key('verdades-escribir')));
      await t.pumpAndSettle();
      final mandar = find.byKey(const Key('verdades-mandar'));
      expect(t.widget<FilledButton>(mandar).onPressed, isNull);
      await t.enterText(find.byKey(const Key('verdades-campo-0')), 'Uno');
      await t.enterText(find.byKey(const Key('verdades-campo-1')), 'Dos');
      await t.enterText(find.byKey(const Key('verdades-campo-2')), 'Tres');
      await t.pump();
      // Falta marcar la mentira.
      expect(t.widget<FilledButton>(mandar).onPressed, isNull);
      await t.tap(find.byKey(const Key('verdades-mentira-2')));
      await t.pump();
      await t.tap(mandar);
      await t.pumpAndSettle();
      expect(escritas.single.$1, ['Uno', 'Dos', 'Tres']);
      expect(escritas.single.$2, 2);
    });

    testWidgets('adivinar la mentira de tu pareja', (t) async {
      final (_, adivinadas) = await abrir(t, [v()]);
      expect(find.text('Xixi escribió tres cosas sobre sí'), findsOne);
      // No se ve cuál es la mentira.
      expect(find.text('MENTIRA'), findsNothing);
      await t.tap(find.byKey(const Key('verdades-frase-1')));
      await t.pump();
      await t.tap(find.byKey(const Key('verdades-adivinar')));
      await t.pump();
      expect(adivinadas, [1]);
    });

    testWidgets('esperando a que tu pareja adivine', (t) async {
      await abrir(t, [v(de: 'a')]);
      expect(find.text('Esperando que Xixi adivine'), findsOne);
      expect(find.text('TU MENTIRA'), findsOne);
    });

    testWidgets('el resultado: descubriste o caíste', (t) async {
      await abrir(t, [v(estado: 'terminada', respuesta: 1)]);
      expect(find.text('¡Descubriste la mentira!'), findsOne);
      expect(find.text('Tú: 1 · Xixi: 0 · en 1 partida'), findsOne);
      await abrir(t, [v(de: 'a', estado: 'terminada', respuesta: 0)]);
      expect(find.text('¡Xixi cayó! No descubrió tu mentira'), findsOne);
      expect(find.text('Ahora escribo las mías'), findsOne);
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
            palabra: const PalabraDelDia(
              dia: '2026-12-13',
              palabra: 'GATOS',
              intentos: {
                'b': ['GATOS'],
              },
            ),
            verdades: const Verdades(
              id: 'v',
              de: 'b',
              frases: ['1', '2', '3'],
              mentira: 0,
            ),
            onPalabra: () {},
            onVerdades: () {},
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
      find.text(
        '¡Xixi ya jugó la palabra de hoy! ¿La sacas en menos intentos?',
      ),
      findsOne,
    );
    await t.scrollUntilVisible(find.text('¡A adivinar!'), 200);
    expect(find.textContaining('¿Descubres cuál es la mentira?'), findsOne);
  });
}
