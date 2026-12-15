import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taotao/models/app_user.dart';
import 'package:taotao/models/casita.dart';
import 'package:taotao/models/mercadito.dart';
import 'package:taotao/screens/casita/casita_screen.dart';

final me = AppUser(uid: 'a', name: 'nayra', pairCode: '');
final partner = AppUser(uid: 'b', name: 'Xixi', pairCode: '');

Widget casita(
  EstadoCasita estado, {
  DateTime? hoy,
  Cuarto cuarto = Cuarto.sala,
  Future<void> Function(Ingrediente)? onMercado,
  Future<void> Function(Receta)? onPedirAntojo,
  Future<void> Function()? onQuitarAntojo,
  Future<bool> Function(Receta)? onPonerEnOlla,
  Future<void> Function(Cosa, String?, String)? onComprarOferta,
}) => MaterialApp(
  home: CasitaView(
    estado: estado,
    movimientos: const [],
    me: me,
    partner: partner,
    onComprar: (c, g, {compraId}) async {},
    onPoner: (l, c) async {},
    onVestir: (g, p, c) async {},
    onCocinar: (r) async => true,
    onPonerEnOlla: onPonerEnOlla ?? (r) async => true,
    onMercado: onMercado,
    onPedirAntojo: onPedirAntojo,
    onQuitarAntojo: onQuitarAntojo,
    onComprarOferta: onComprarOferta,
    cuartoInicial: cuarto,
    hoy: hoy ?? DateTime(2026, 12, 9, 10),
  ),
);

Future<void> irACocinar(WidgetTester t) async {
  await t.ensureVisible(find.text('Ir a cocinar'));
  await t.tap(find.text('Ir a cocinar'));
  await t.pumpAndSettle();
}

void main() {
  group('Mercadito', () {
    test('vende todo menos lo de fiesta, a su precio', () {
      expect(Mercadito.venden, isNot(contains(Ingrediente.pavo)));
      expect(Mercadito.venden, contains(Ingrediente.huevo));
      expect(Mercadito.precio(Ingrediente.sal), 4);
      expect(Mercadito.precio(Ingrediente.queso), 6);
      expect(Mercadito.precio(Ingrediente.pollo), 8);
      expect(Mercadito.precio(Ingrediente.tomate), 10);
    });

    test('los precios son los mismos que en las reglas', () {
      final reglas = File('firestore.rules').readAsStringSync();
      final i = reglas.indexOf('function preciosMercado()');
      final bloque = reglas.substring(i, reglas.indexOf('}', i + 30));
      for (final ing in Mercadito.venden) {
        expect(
          bloque,
          contains("'${ing.name}': ${Mercadito.precio(ing)}"),
          reason: ing.name,
        );
      }
    });

    test('suelto sale más caro que en la caja del repartidor', () {
      // La caja cuesta 60 y trae ~25 cosas: unas 2,4 cada una.
      for (final i in Ingrediente.basicos) {
        expect(Mercadito.precio(i), greaterThan(60 / 25), reason: i.name);
      }
    });

    testWidgets('comprar un huevo desde la despensa', (t) async {
      final compradas = <Ingrediente>[];
      await t.pumpWidget(
        casita(
          EstadoCasita.fromMap({
            'pescaditos': 20,
            'tenemos': ['cuarto_cocina'],
            'reparto': '2026-12-07',
          }),
          cuarto: Cuarto.cocina,
          onMercado: (i) async => compradas.add(i),
        ),
      );
      await irACocinar(t);
      await t.ensureVisible(find.byKey(const Key('abrir-mercadito')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('abrir-mercadito')));
      await t.pumpAndSettle();
      expect(find.text('Mercadito'), findsWidgets);
      await t.ensureVisible(find.byKey(const Key('mercado-huevo')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('mercado-huevo')));
      await t.pumpAndSettle();
      expect(compradas, [Ingrediente.huevo]);
      expect(find.text('Tienen 1 huevo'), findsOne);
      // Quedan 16: alcanza para un tomate (10), no para dos.
      await t.scrollUntilVisible(
        find.byKey(const Key('mercado-tomate')),
        200,
        scrollable: find.descendant(
          of: find.byType(DraggableScrollableSheet),
          matching: find.byType(Scrollable),
        ),
      );
      await t.ensureVisible(find.byKey(const Key('mercado-tomate')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('mercado-tomate')));
      await t.pumpAndSettle();
      expect(compradas.last, Ingrediente.tomate);
      final caro = t.widget<FilledButton>(
        find.byKey(const Key('mercado-tomate')),
      );
      expect(caro.onPressed, isNull, reason: 'quedan 6, el tomate cuesta 10');
    });
  });

  group('Antojos', () {
    final base = {
      'pescaditos': 50,
      'tenemos': ['cuarto_cocina'],
      'reparto': '2026-12-07',
    };

    test('se lee el antojo de la casita', () {
      final e = EstadoCasita.fromMap({
        'antojo': {
          'id': 'sopaTomate_1',
          'receta': 'sopaTomate',
          'nombre': 'sopa de tomate',
          'de': 'b',
          'en': 1,
        },
      });
      expect(e.antojo?.receta, Receta.sopaTomate);
      expect(e.antojo?.de, 'b');
      expect(EstadoCasita.fromMap({'antojo': 'mucho'}).antojo, isNull);
    });

    testWidgets('pedir un antojo', (t) async {
      Receta? pedido;
      await t.pumpWidget(
        casita(
          EstadoCasita.fromMap(base),
          cuarto: Cuarto.cocina,
          onPedirAntojo: (r) async => pedido = r,
        ),
      );
      await irACocinar(t);
      await t.tap(find.byKey(const Key('pedir-antojo')));
      await t.pumpAndSettle();
      expect(find.text('¿Qué se te antoja?'), findsOne);
      expect(find.byKey(const Key('antojo-panCasero')), findsNothing);
      await t.tap(find.byKey(Key('antojo-${Receta.values.first.name}')));
      await t.pumpAndSettle();
      expect(pedido, Receta.values.first);
      expect(find.textContaining('Le contamos a Xixi'), findsOne);
    });

    testWidgets('el antojo de la pareja: comprar lo que falta y cocinarlo', (
      t,
    ) async {
      const receta = Receta.sopaTomate;
      final compradas = <Ingrediente>[];
      Receta? enLaOlla;
      Map<String, Object?> antojo(String de) => {
        'id': '${receta.name}_1',
        'receta': receta.name,
        'nombre': receta.nombre,
        'de': de,
        'en': 1,
      };
      await t.pumpWidget(
        casita(
          EstadoCasita.fromMap({...base, 'antojo': antojo('b')}),
          cuarto: Cuarto.cocina,
          onMercado: (i) async => compradas.add(i),
        ),
      );
      await irACocinar(t);
      expect(
        find.textContaining('A Xixi se le antoja ${receta.nombre}'),
        findsOne,
      );
      await t.tap(find.byKey(const Key('antojo-comprar')));
      await t.pumpAndSettle();
      final falta = {
        for (final e in receta.ingredientes.entries)
          for (var k = 0; k < e.value; k++) e.key,
      };
      expect(compradas.toSet(), falta);

      // Con la despensa llena, se pone en la olla.
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        casita(
          EstadoCasita.fromMap({
            ...base,
            'antojo': antojo('b'),
            'despensa': {
              for (final e in receta.ingredientes.entries) e.key.name: e.value,
            },
          }),
          cuarto: Cuarto.cocina,
          onPonerEnOlla: (r) async {
            enLaOlla = r;
            return true;
          },
        ),
      );
      await irACocinar(t);
      await t.tap(find.byKey(const Key('antojo-cocinar')));
      await t.pumpAndSettle();
      expect(enLaOlla, receta);
    });

    testWidgets('mi antojo se puede quitar', (t) async {
      var quitado = false;
      await t.pumpWidget(
        casita(
          EstadoCasita.fromMap({
            ...base,
            'antojo': {
              'id': 'x_1',
              'receta': 'sopaTomate',
              'nombre': 'sopa de tomate',
              'de': 'a',
              'en': 1,
            },
          }),
          cuarto: Cuarto.cocina,
          onQuitarAntojo: () async => quitado = true,
        ),
      );
      await irACocinar(t);
      expect(find.textContaining('Le dijiste a Xixi'), findsOne);
      await t.tap(find.text('Ya no se me antoja'));
      await t.pumpAndSettle();
      expect(quitado, isTrue);
    });
  });

  group('Oferta del día', () {
    test('el día es el de la hora universal', () {
      expect(
        OfertaDelDia.dia(DateTime.utc(2026, 12, 13, 23, 30)),
        '2026-12-13',
      );
    });

    test('es la misma para los dos y cambia de un día a otro', () {
      const e = EstadoCasita.vacio;
      final hoy = DateTime(2026, 12, 9);
      final a = OfertaDelDia.de('2026-12-09', e, hoy: hoy);
      expect(a, isNotNull);
      expect(OfertaDelDia.de('2026-12-09', e, hoy: hoy), a);
      final semana = {
        for (var d = 1; d <= 7; d++)
          OfertaDelDia.de('2026-12-0$d', e, hoy: hoy)?.id,
      };
      expect(semana.length, greaterThan(3));
    });

    test('no ofrece lo que ya tienen ni cuartos cerrados', () {
      final hoy = DateTime(2026, 12, 9);
      for (var d = 1; d <= 28; d++) {
        final dia = '2026-11-${d.toString().padLeft(2, '0')}';
        final c = OfertaDelDia.de(dia, EstadoCasita.vacio, hoy: hoy)!;
        expect(c.esCuarto, isFalse);
        if (c.lugar case final l?) expect(l.cuarto, Cuarto.sala, reason: c.id);
        expect(c.aLaVenta(hoy), isTrue);
        // Si ya la tienen, la oferta pasa a otra.
        if (!c.esComida && !c.semilla) {
          final con = EstadoCasita.fromMap({
            'tenemos': [c.id],
          });
          expect(OfertaDelDia.de(dia, con, hoy: hoy)?.id, isNot(c.id));
        }
      }
    });

    test('el descuento es de 30 % redondeado a 5', () {
      final c = Catalogo.cosas.firstWhere((c) => c.precio == 100);
      expect(OfertaDelDia.precio(c), 70);
      final barata = Catalogo.cosas.firstWhere((c) => c.precio == 20);
      expect(OfertaDelDia.precio(barata), 15);
    });

    testWidgets('comprar la oferta y ver que ya la aprovecharon', (t) async {
      final hoy = DateTime(2026, 12, 9, 10);
      final dia = OfertaDelDia.dia(hoy);
      final oferta = OfertaDelDia.de(dia, EstadoCasita.vacio, hoy: hoy)!;
      (Cosa, String?, String)? comprada;
      await t.pumpWidget(
        casita(
          const EstadoCasita(pescaditos: 2000),
          hoy: hoy,
          onComprarOferta: (c, g, d) async => comprada = (c, g, d),
        ),
      );
      await t.scrollUntilVisible(
        find.byKey(const Key('oferta-card')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(oferta.nombre), findsWidgets);
      await t.tap(find.byKey(const Key('oferta-comprar')));
      await t.pumpAndSettle();
      expect(
        find.textContaining('${OfertaDelDia.precio(oferta)} pescaditos'),
        findsOne,
      );
      await t.tap(find.byKey(const Key('oferta-si')));
      await t.pumpAndSettle();
      expect(comprada?.$1, oferta);
      expect(comprada?.$3, dia);

      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        casita(
          EstadoCasita(pescaditos: 2000, oferta: dia),
          hoy: hoy,
          onComprarOferta: (c, g, d) async {},
        ),
      );
      await t.scrollUntilVisible(
        find.byKey(const Key('oferta-card')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const Key('oferta-comprar')), findsNothing);
      expect(find.textContaining('aprovecharon', findRichText: true), findsOne);
    });
  });
}
