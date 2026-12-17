import 'package:flutter_test/flutter_test.dart';
import 'package:taotao/models/casita.dart';
import 'package:taotao/models/mercadito.dart';

void main() {
  test('hay accesorios nuevos para grandes y para bebés', () {
    final grandes = Catalogo.ropa.where((c) => c.parte != Parte.cuerpo);
    expect(grandes.map((c) => c.id), containsAll(['lentes_corazon', 'tiara']));
    // 8 accesorios y 8 de ropita (contando los de Navidad).
    expect(Catalogo.ropaBebe, hasLength(16));
    expect(Catalogo.ropa.any((c) => c.paraBebe), isFalse);
  });

  test('los accesorios de bebé solo se los ponen los bebés', () {
    const estado = EstadoCasita(
      tenemos: {'bebe_calico', 'mini_lentes', 'mini_corona', 'lentes'},
      ropa: {
        'bebe_calico': {'cara': 'mini_lentes', 'cabeza': 'mini_corona'},
        // Un accesorio de bebé en un gatito grande no cuenta.
        'naranja': {'cara': 'mini_lentes'},
        // Ni uno de grande en un bebé.
        'bebe_negrito': {'cara': 'lentes'},
      },
    );
    final calico = Catalogo.porId('bebe_calico')!;
    expect(estado.accesoriosDe(calico).map((c) => c.id), [
      'mini_lentes',
      'mini_corona',
    ]);
    expect(estado.prenda('naranja', Parte.cara), isNull);
    expect(estado.prenda('bebe_negrito', Parte.cara), isNull);
    final lentitos = Catalogo.porId('mini_lentes')!;
    expect(estado.quienesPuedenUsar(lentitos), ['bebe_calico']);
    expect(estado.quienLleva(lentitos), ['bebe_calico']);
    expect(estado.quienesPuedenUsar(Catalogo.porId('lentes')!), [
      'naranja',
      'blanco',
    ]);
  });

  test('la oferta del día no ofrece cosas de bebé', () {
    expect(OfertaDelDia.candidatas.any((c) => c.paraBebe), isFalse);
  });
}
