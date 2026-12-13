import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:taotao/models/album.dart';
import 'package:taotao/models/app_user.dart';
import 'package:taotao/models/casita.dart';
import 'package:taotao/screens/casita/album_screen.dart';
import 'package:taotao/screens/casita/casita_screen.dart';

final me = AppUser(uid: 'a', name: 'nayra', pairCode: '');
final partner = AppUser(uid: 'b', name: 'Xixi', pairCode: '');

/// Un JPG chiquito de verdad (para las fotos del álbum).
final jpg = base64Encode(
  img.encodeJpg(
    img.Image(width: 28, height: 24)..clear(img.ColorRgb8(43, 58, 117)),
  ),
);

Widget casita(
  EstadoCasita estado, {
  DateTime? hoy,
  Cuarto cuarto = Cuarto.sala,
  Future<bool> Function()? onAmasarPan,
  Future<bool> Function()? onHornearPan,
  Future<Maceta?> Function()? onRegar,
  VoidCallback? onAlbum,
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
    onPonerEnOlla: (r) async => true,
    onAmasarPan: onAmasarPan,
    onHornearPan: onHornearPan,
    onRegar: onRegar,
    onAlbum: onAlbum,
    cuartoInicial: cuarto,
    hoy: hoy ?? DateTime(2026, 12, 9, 10),
  ),
);

void main() {
  group('Pan casero', () {
    test('la masa tarda en crecer', () {
      final amasado = DateTime(2026, 12, 9, 10);
      final pan = PanCasero.fromMap({
        'de': 'a',
        'en': amasado.millisecondsSinceEpoch,
      })!;
      expect(pan.listo(amasado.add(const Duration(hours: 1))), isFalse);
      expect(
        PanCasero.texto(pan.falta(amasado.add(const Duration(minutes: 50)))),
        '2 h 10 min',
      );
      expect(pan.listo(amasado.add(PanCasero.crece)), isTrue);
      expect(PanCasero.fromMap('masa'), isNull);
    });

    test('el pan no sale en el menú de la olla y se amasa', () {
      final e = EstadoCasita.fromMap({
        'despensa': {'trigo': 2, 'sal': 1, 'mantequilla': 1},
      });
      expect(e.disponible(Receta.panCasero, DateTime(2026, 12, 9)), isFalse);
      expect(e.puedeCocinar(Receta.panCasero), isTrue);
      expect(Receta.panCasero.paso, PasoCocina.amasar);
    });

    testWidgets('amasar, esperar que crezca y hornear', (t) async {
      final hoy = DateTime(2026, 12, 9, 10);
      var amasado = 0;
      var horneado = 0;
      final base = {
        'tenemos': ['cuarto_cocina'],
        'reparto': '2026-12-07',
        'despensa': {'trigo': 2, 'sal': 1, 'mantequilla': 1},
      };
      Future<void> abrirCocina(EstadoCasita e, DateTime cuando) async {
        await t.pumpWidget(const SizedBox());
        await t.pumpWidget(
          casita(
            e,
            hoy: cuando,
            cuarto: Cuarto.cocina,
            onAmasarPan: () async {
              amasado++;
              return true;
            },
            onHornearPan: () async {
              horneado++;
              return true;
            },
          ),
        );
        await t.ensureVisible(find.text('Ir a cocinar'));
        await t.tap(find.text('Ir a cocinar'));
        await t.pumpAndSettle();
      }

      await abrirCocina(EstadoCasita.fromMap(base), hoy);
      expect(find.text('Pan desde cero'), findsOne);
      await t.tap(find.byKey(const Key('pan-amasar')));
      await t.pumpAndSettle();
      for (var i = 0; i < PasoCocina.amasar.veces; i++) {
        await t.tap(find.byKey(const Key('paso-tocar')));
        await t.pump(const Duration(milliseconds: 200));
      }
      await t.pump(const Duration(seconds: 1));
      await t.pumpAndSettle();
      expect(amasado, 1);
      expect(find.textContaining('La masa quedó creciendo'), findsOne);

      final conMasa = EstadoCasita.fromMap({
        ...base,
        'pan': {'de': 'b', 'en': hoy.millisecondsSinceEpoch},
      });
      await abrirCocina(conMasa, hoy.add(const Duration(hours: 1)));
      expect(find.text('La masa está creciendo'), findsOne);
      expect(
        find.textContaining(
          'Xixi amasó la masa. Faltan 2 h',
          findRichText: true,
        ),
        findsOne,
      );
      expect(find.byKey(const Key('pan-hornear')), findsNothing);

      await abrirCocina(conMasa, hoy.add(const Duration(hours: 3)));
      expect(find.text('¡Ya creció la masa!'), findsOne);
      await t.tap(find.byKey(const Key('pan-hornear')));
      await t.pumpAndSettle();
      expect(horneado, 1);
      expect(find.textContaining('¡Salió el pan casero!'), findsOne);
    });
  });

  group('Maceta', () {
    final lunes = DateTime(2026, 12, 7, 9);
    const los2 = ['a', 'b'];

    test('crece cuando la riegan los dos en la semana', () {
      var m = Maceta.nueva;
      m = m.regar('a', lunes, los2)!;
      expect(m.etapa, 0);
      expect(m.regar('a', lunes.add(const Duration(days: 1)), los2), isNull);
      m = m.regar('b', lunes.add(const Duration(days: 3)), los2)!;
      expect(m.etapa, 1);
      expect(m.nombre, 'Un brote');
      // La semana siguiente empieza de nuevo.
      final otra = lunes.add(const Duration(days: 7));
      expect(m.regaronEn(otra), isEmpty);
      m = m.regar('b', otra, los2)!;
      expect(m.etapa, 1);
      m = m.regar('a', otra, los2)!;
      expect(m.etapa, 2);
    });

    test('regar una semana solo uno no la hace crecer', () {
      var m = Maceta.nueva.regar('a', lunes, los2)!;
      m = m.regar('a', lunes.add(const Duration(days: 7)), los2)!;
      expect(m.etapa, 0);
    });

    test('sin pareja crece con uno', () {
      expect(Maceta.nueva.regar('a', lunes, const ['a'])!.etapa, 1);
    });

    test('después de la flor le salen más flores', () {
      expect(const Maceta(etapa: Maceta.conFlor).nombre, 'Una flor');
      expect(const Maceta(etapa: Maceta.conFlor + 2).nombre, '3 flores');
    });

    test('se guarda y se lee igual', () {
      final m = Maceta.nueva.regar('a', lunes, los2)!;
      final leida = Maceta.fromMap(m.datos());
      expect(leida.etapa, 0);
      expect(leida.semana, '2026-12-07');
      expect(leida.regaron, ['a']);
      expect(Maceta.fromMap('x').etapa, 0);
    });

    testWidgets('regar desde la sala', (t) async {
      var regadas = 0;
      final estado = EstadoCasita.fromMap({
        'maceta': {
          'etapa': 1,
          'semana': '2026-12-07',
          'regaron': ['b'],
        },
      });
      await t.pumpWidget(
        casita(
          estado,
          onRegar: () async {
            regadas++;
            return estado.maceta.regar('a', DateTime(2026, 12, 9), ['a', 'b']);
          },
        ),
      );
      await t.scrollUntilVisible(
        find.byKey(const Key('maceta-regar')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Nuestra maceta: un brote'), findsOne);
      expect(
        find.text('Esta semana: tú todavía no · Xixi ya la regó'),
        findsOne,
      );
      await t.tap(find.byKey(const Key('maceta-regar')));
      await t.pump();
      expect(regadas, 1);
      expect(find.text('¡Creció! Ahora tienen unas hojitas.'), findsOne);
    });
  });

  testWidgets('hacerles cariño a los gatitos', (t) async {
    final hoy = DateTime(2026, 12, 9, 10);
    final estado = EstadoCasita.fromMap(const {});
    await t.pumpWidget(
      casita(estado, hoy: hoy, cuarto: estado.dondeEstan(hoy)),
    );
    await t.scrollUntilVisible(
      find.byKey(const Key('hacer-carino')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(find.byKey(const Key('hacer-carino')));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('prrr… prrr…'), findsWidgets);
    expect(find.text('¡Los gatitos ronronean felices!'), findsOne);
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
    expect(find.text('Hacerles cariño'), findsOne);
  });

  group('Álbum', () {
    testWidgets('el botón de la sala abre el álbum', (t) async {
      var abierto = 0;
      await t.pumpWidget(
        casita(EstadoCasita.fromMap(const {}), onAlbum: () => abierto++),
      );
      await t.scrollUntilVisible(
        find.byKey(const Key('abrir-album')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.tap(find.byKey(const Key('abrir-album')));
      expect(abierto, 1);
    });

    testWidgets('agregar una foto con lo que dice y ponerla en el cuadro', (
      t,
    ) async {
      final fotos = <FotoAlbum>[];
      String? portada;
      late StateSetter refrescar;
      await t.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, set) {
              refrescar = set;
              return AlbumView(
                fotos: List.of(fotos),
                yo: 'a',
                pareja: 'Xixi',
                elegirFoto: () async => jpg,
                onAgregar: (j, pie) async => refrescar(
                  () => fotos.insert(
                    0,
                    FotoAlbum(
                      id: 'f${fotos.length}',
                      jpg: j,
                      de: 'a',
                      pie: pie,
                      en: DateTime(2026, 12, 9),
                    ),
                  ),
                ),
                onPie: (f, pie) async {},
                onBorrar: (f) async => refrescar(() => fotos.remove(f)),
                onPortada: (f) async => portada = f.jpg,
              );
            },
          ),
        ),
      );
      expect(find.textContaining('Todavía no hay fotos'), findsOne);
      await t.tap(find.text('Agregar foto'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('album-pie')), 'Nuestro viaje');
      await t.tap(find.byKey(const Key('album-guardar')));
      await t.pumpAndSettle();
      expect(find.text('Nuestro viaje'), findsOne);

      await t.tap(find.byKey(const Key('album-foto-0')));
      await t.pumpAndSettle();
      expect(find.text('La pusiste tú el 9 dic 2026'), findsOne);
      await t.tap(find.byKey(const Key('album-portada')));
      await t.pumpAndSettle();
      expect(portada, jpg);
      expect(find.textContaining('ya está en el cuadro de la sala'), findsOne);

      await t.tap(find.byKey(const Key('album-foto-0')));
      await t.pumpAndSettle();
      await t.tap(find.text('Quitar del álbum'));
      await t.pumpAndSettle();
      await t.tap(find.text('Quitar'));
      await t.pumpAndSettle();
      expect(fotos, isEmpty);
    });

    testWidgets('el álbum lleno no deja agregar más', (t) async {
      await t.pumpWidget(
        MaterialApp(
          home: AlbumView(
            fotos: [
              for (var i = 0; i < FotoAlbum.maximo; i++)
                FotoAlbum(id: '$i', jpg: jpg, de: 'b'),
            ],
            yo: 'a',
            onAgregar: (j, p) async {},
            onPie: (f, p) async {},
            onBorrar: (f) async {},
            onPortada: (f) async {},
          ),
        ),
      );
      expect(find.text('El álbum está lleno'), findsOne);
    });

    test('una foto se lee del documento', () {
      expect(FotoAlbum.fromMap('x', {'jpg': jpg, 'de': 'a'})!.pie, '');
      expect(FotoAlbum.fromMap('x', {'de': 'a'}), isNull);
    });
  });

  test('hay dibujo para el plato del pan casero', () {
    expect(File('assets/casita/plato_pan_casero.png').existsSync(), isTrue);
  });
}
