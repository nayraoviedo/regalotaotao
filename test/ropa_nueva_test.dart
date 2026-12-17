import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:taotao/models/casita.dart';

void main() {
  test('la ropa de pareja se la ponen los dos gatitos, sin dueño', () {
    final c = Catalogo.porId('sueter_medio_corazon')!;
    expect(c.deDos, isTrue);
    final e = EstadoCasita.fromMap({
      'tenemos': ['sueter_medio_corazon'],
      'ropa': {
        'naranja': {'cuerpo': 'sueter_medio_corazon'},
        'blanco': {'cuerpo': 'sueter_medio_corazon'},
      },
      // Aunque una escritura vieja le haya puesto dueño, es de los dos.
      'ropaDueno': {'sueter_medio_corazon': 'naranja'},
    });
    expect(e.duenoDe(c), isNull);
    expect(e.quienLleva(c), ['naranja', 'blanco']);
  });

  test('los bebés llevan ropita de cuerpo debajo de sus accesorios', () {
    final e = EstadoCasita.fromMap({
      'tenemos': ['bebe_naranja', 'mini_enterito_osito', 'mini_lacito'],
      'bebes': {'bebe_naranja': {}},
      'ropa': {
        'bebe_naranja': {
          'cuerpo': 'mini_enterito_osito',
          'cabeza': 'mini_lacito',
        },
      },
    });
    final bebe = Catalogo.porId('bebe_naranja')!;
    expect(e.accesoriosDe(bebe).map((c) => c.id), [
      'mini_enterito_osito',
      'mini_lacito',
    ]);
  });

  test('la ropa de fiestas solo se vende en su fecha', () {
    final reno = Catalogo.porId('pijama_reno')!;
    expect(reno.aLaVenta(DateTime(2026, 12, 20)), isTrue);
    expect(reno.aLaVenta(DateTime(2026, 7, 20)), isFalse);
    final calabaza = Catalogo.porId('disfraz_calabaza')!;
    expect(calabaza.aLaVenta(DateTime(2026, 10, 30)), isTrue);
    expect(calabaza.aLaVenta(DateTime(2026, 12, 20)), isFalse);
  });

  test('cada cosa nueva tiene su dibujo', () {
    const grandes = [
      'pijama_reno',
      'bufanda_navidad',
      'chaqueta_roja',
      'sueter_cupido',
      'disfraz_calabaza',
      'sueter_medio_corazon',
      'pijamas_pareja',
      'gorros_pareja',
      'bufandas_pareja',
    ];
    for (final id in grandes) {
      for (final g in ['naranja', 'blanco']) {
        expect(
          File(Catalogo.porId(id)!.assetRopa(g)).existsSync(),
          isTrue,
          reason: '$id $g',
        );
      }
    }
    for (final c in Catalogo.ropaBebe) {
      for (final q in ['a', 'b', 'zz']) {
        expect(File(c.assetBebe(q)).existsSync(), isTrue, reason: '${c.id} $q');
      }
    }
    const casa = [
      'estufa_amarilla',
      'pared_cocina_azul',
      'mesa_celeste',
      'repisa_teteras',
      'comedero_pescadito',
      'lampara_estrella',
      'cuadro_gatito_luna',
      'planta_limonero',
      'alfombra_estrella_cama',
      'velador_libros',
      'lavamanos_estrella',
      'repisa_bano_patitos',
      'arenero_menta',
      'frasco_luciernagas',
      'colgante_nubes',
      'juguetes_tren',
    ];
    for (final id in casa) {
      final c = Catalogo.porId(id)!;
      expect(c.lugar, isNotNull, reason: id);
      expect(File(c.asset).existsSync(), isTrue, reason: id);
    }
  });
}
