import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taotao/models/casita.dart';
import 'package:taotao/screens/casita/paso_cocina.dart';

/// Abre el minijuego de [r] encima de una pantalla y devuelve lo que salió.
Future<List<bool>> abrir(WidgetTester t, Receta r) async {
  final salio = <bool>[];
  await t.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async =>
              salio.add(await abrirPasoCocina(context, r, 'Beto')),
          child: const Text('abrir'),
        ),
      ),
    ),
  );
  await t.tap(find.text('abrir'));
  // La flecha de voltear nunca se queda quieta: sin pumpAndSettle.
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));
  return salio;
}

void main() {
  test('cada receta tiene su paso', () {
    expect(Receta.pizzaMargarita.paso, PasoCocina.amasar);
    expect(Receta.rollosCanela.paso, PasoCocina.amasar);
    expect(Receta.batidoFresa.paso, PasoCocina.licuar);
    expect(Receta.panquequesArandanos.paso, PasoCocina.voltear);
    expect(Receta.ramen.paso, PasoCocina.revolver);
    expect(Receta.sushi.paso, PasoCocina.enrollar);
    expect(Receta.ensalada.paso, PasoCocina.picar);
    for (final p in PasoCocina.values) {
      expect(p.veces, greaterThan(0));
    }
  });

  test('el Worker usa los mismos pasos que la app', () {
    final js = File('worker/src/index.js').readAsStringSync();
    final bloque = RegExp(
      r'const PASOS_COCINA = \{(.*?)\n\};',
      dotAll: true,
    ).firstMatch(js)!.group(1)!;
    for (final linea in bloque.split('\n').where((l) => l.contains(':'))) {
      final paso = PasoCocina.values.byName(linea.split(':').first.trim());
      final recetas = RegExp(r'"(\w+)"').allMatches(linea).map((m) => m[1]!);
      for (final r in recetas) {
        expect(Receta.values.byName(r).paso, paso, reason: r);
      }
      expect(
        recetas.length,
        Receta.values.where((r) => r.paso == paso).length,
        reason: paso.name,
      );
    }
  });

  testWidgets('amasar: tocar la masa hasta que esté', (t) async {
    final salio = await abrir(t, Receta.pizzaMargarita);
    expect(find.text('Amasar: ${Receta.pizzaMargarita.nombre}'), findsOne);
    expect(find.textContaining('Te toca amasar'), findsOne);
    for (var i = 0; i < PasoCocina.amasar.veces; i++) {
      await t.tap(find.byKey(const Key('paso-tocar')));
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('¡Listo! Ya sale…'), findsOne);
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(salio, [true]);
  });

  testWidgets('licuar: hay que mantener apretado', (t) async {
    final salio = await abrir(t, Receta.batidoFresa);
    final boton = find.byKey(const Key('paso-licuar'));
    // Soltar antes de tiempo no alcanza.
    var g = await t.startGesture(t.getCenter(boton));
    await t.pump(const Duration(milliseconds: 500));
    await g.up();
    await t.pump();
    expect(find.text('Sigue apretando, ¡falta poquito!'), findsOne);
    g = await t.startGesture(t.getCenter(boton));
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    await g.up();
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(salio, [true]);
  });

  testWidgets('voltear: fuera de lo amarillo no cuenta', (t) async {
    final salio = await abrir(t, Receta.crepasFresa);
    // Al empezar la flecha está a la izquierda, fuera de la zona.
    await t.tap(find.byKey(const Key('paso-tocar')));
    await t.pump();
    expect(find.textContaining('¡Casi!'), findsOne);
    // La flecha tarda 1,4 s en cruzar: pasa por el medio a los 0,7 s y
    // otra vez 1,4 s después, de vuelta.
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.byKey(const Key('paso-tocar')));
    await t.pump();
    expect(find.text('¡Bien! Una vez más.'), findsOne);
    await t.pump(const Duration(milliseconds: 1400));
    await t.tap(find.byKey(const Key('paso-tocar')));
    await t.pump();
    expect(find.text('¡Listo! Ya sale…'), findsOne);
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(salio, [true]);
  });

  testWidgets('enrollar: cerrar cada uno', (t) async {
    final salio = await abrir(t, Receta.dumplings);
    for (var i = 0; i < PasoCocina.enrollar.veces; i++) {
      await t.tap(find.byKey(Key('paso-rollo-$i')));
      await t.pump();
    }
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(salio, [true]);
  });

  testWidgets('salir sin terminar no cocina', (t) async {
    final salio = await abrir(t, Receta.ensalada);
    await t.tap(find.byKey(const Key('paso-tocar')));
    await t.pump(const Duration(milliseconds: 200));
    await t.pageBack();
    await t.pumpAndSettle();
    expect(salio, [false]);
  });
}
