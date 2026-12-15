import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taotao/models/calendario.dart';
import 'package:taotao/screens/calendario/calendario_screen.dart';

Plan plan({
  String id = 'p1',
  String titulo = 'Nos vemos',
  TipoPlan tipo = TipoPlan.vernos,
  required DateTime en,
  bool todoElDia = true,
  bool especial = false,
  String? nota,
}) => Plan(
  id: id,
  titulo: titulo,
  tipo: tipo,
  en: en,
  todoElDia: todoElDia,
  especial: especial,
  nota: nota,
  creadoPor: 'a',
);

void main() {
  group('Calendario del mes', () {
    test('junta planes, cumpleaños, aniversario, hitos y fiestas', () {
      final ev = Calendario.delMes(
        2026,
        12,
        uid: 'a',
        miNombre: 'Ana',
        partnerName: 'Beto',
        miCumple: '12-03',
        suCumple: '01-20',
        // 2025-12-10: el 10 de diciembre de 2026 es su primer aniversario;
        // el día 100 fue en marzo y el 400 cae el 14 de enero de 2027.
        inicioPareja: DateTime(2025, 12, 10),
        planes: [
          plan(en: DateTime(2026, 12, 24, 20), todoElDia: false),
          plan(id: 'p2', en: DateTime(2027, 1, 2)),
        ],
      );
      String? de(int dia, TipoEvento tipo) => ev
          .where((e) => e.dia.day == dia && e.tipo == tipo)
          .map((e) => e.titulo)
          .firstOrNull;
      expect(de(3, TipoEvento.cumple), 'Tu cumpleaños');
      expect(de(10, TipoEvento.aniversario), 'Su primer aniversario');
      expect(de(25, TipoEvento.fiesta), 'Navidad');
      expect(de(24, TipoEvento.plan), 'Nos vemos');
      expect(ev.where((e) => e.tipo == TipoEvento.hito), isEmpty);
      // El cumpleaños de enero y el plan de enero no salen en diciembre.
      expect(ev.where((e) => e.dia.month != 12), isEmpty);
      expect(ev.where((e) => e.tipo == TipoEvento.cumple), hasLength(1));
    });

    test('cada 100 días juntos sale un hito', () {
      final ev = Calendario.delMes(
        2026,
        3,
        uid: 'a',
        miNombre: 'Ana',
        partnerName: 'Beto',
        inicioPareja: DateTime(2025, 12, 10),
      );
      final hito = ev.singleWhere((e) => e.tipo == TipoEvento.hito);
      expect(hito.titulo, '100 días juntos');
      expect(hito.dia, DateTime(2026, 3, 20));
    });

    test('el 29 de febrero cae el 28 si el año no es bisiesto', () {
      expect(Calendario.mismoDia(2027, 2, 29), DateTime(2027, 2, 28));
      expect(Calendario.mismoDia(2028, 2, 29), DateTime(2028, 2, 29));
    });

    test('ordena por día; los de todo el día van antes que los de hora', () {
      final ev = Calendario.delMes(
        2026,
        12,
        uid: 'a',
        miNombre: 'Ana',
        partnerName: 'Beto',
        planes: [
          plan(
            id: 'tarde',
            titulo: 'Cena',
            en: DateTime(2026, 12, 25, 21),
            todoElDia: false,
          ),
          plan(
            id: 'manana',
            titulo: 'Desayuno',
            en: DateTime(2026, 12, 25, 9),
            todoElDia: false,
          ),
        ],
      );
      final del25 = [
        for (final e in ev)
          if (e.dia.day == 25) e.titulo,
      ];
      expect(del25, ['Navidad', 'Desayuno', 'Cena']);
    });
  });

  group('Planes', () {
    final ahora = DateTime(2026, 12, 11, 10);

    test('aviso una hora antes, o a las 9 si es de todo el día', () {
      expect(
        Plan.avisoPara(DateTime(2026, 12, 12, 20), false, ahora),
        DateTime(2026, 12, 12, 19),
      );
      expect(
        Plan.avisoPara(DateTime(2026, 12, 12), true, ahora),
        DateTime(2026, 12, 12, 9),
      );
      // Falta menos de una hora: avisa a la hora del plan.
      expect(
        Plan.avisoPara(DateTime(2026, 12, 11, 10, 30), false, ahora),
        DateTime(2026, 12, 11, 10, 30),
      );
      // Ya pasó: no hay aviso.
      expect(Plan.avisoPara(DateTime(2026, 12, 11), true, ahora), isNull);
    });

    test('los datos para guardar', () {
      final d = Plan.datos(
        titulo: '  Videollamada ',
        tipo: TipoPlan.llamada,
        en: DateTime(2026, 12, 12, 20),
        todoElDia: false,
        especial: false,
        nota: '  ',
        ahora: ahora,
      );
      expect(d['titulo'], 'Videollamada');
      expect(d['tipo'], 'llamada');
      expect(d['nota'], isNull);
      expect(
        (d['avisarEn']! as Timestamp).toDate(),
        DateTime(2026, 12, 12, 19),
      );
      // Todo el día: se guarda como la medianoche UTC de ese día.
      final t = Plan.datos(
        titulo: 'Nos vemos',
        tipo: TipoPlan.vernos,
        en: DateTime(2026, 12, 20),
        todoElDia: true,
        especial: true,
        ahora: ahora,
      );
      expect(
        (t['en']! as Timestamp).toDate().toUtc(),
        DateTime.utc(2026, 12, 20),
      );
    });

    test('el próximo: el especial gana; si no, uno de esta semana', () {
      final cerca = plan(
        id: 'cerca',
        titulo: 'Peli',
        en: DateTime(2026, 12, 13),
      );
      final lejos = plan(
        id: 'lejos',
        titulo: 'Nos vemos',
        en: DateTime(2027, 2, 1),
        especial: true,
      );
      final viejo = plan(
        id: 'viejo',
        en: DateTime(2026, 12, 1),
        especial: true,
      );
      expect(Plan.proximo([cerca, lejos, viejo], ahora)?.id, 'lejos');
      expect(Plan.proximo([cerca, viejo], ahora)?.id, 'cerca');
      expect(Plan.proximo([plan(en: DateTime(2026, 12, 30))], ahora), isNull);
      // Un plan de todo el día de hoy todavía cuenta.
      expect(
        Plan.proximo([plan(en: DateTime(2026, 12, 11))], ahora),
        isNotNull,
      );
    });

    test('cuánto falta', () {
      expect(Plan.faltan(DateTime(2026, 12, 11), ahora), '¡Es hoy!');
      expect(Plan.faltan(DateTime(2026, 12, 12), ahora), 'Mañana');
      expect(Plan.faltan(DateTime(2026, 12, 31), ahora), 'Faltan 20 días');
    });
  });

  group('Pantalla del calendario', () {
    Widget app(Widget child) => MaterialApp(home: child);

    testWidgets('muestra el mes, lo de hoy y lo de otro día', (t) async {
      await t.binding.setSurfaceSize(const Size(420, 1100));
      DateTime? agregado;
      Plan? editado;
      final cena = plan(
        titulo: 'Cena juntos',
        tipo: TipoPlan.cita,
        en: DateTime(2026, 12, 24, 20),
        todoElDia: false,
        nota: 'llevar flores',
      );
      await t.pumpWidget(
        app(
          CalendarioView(
            uid: 'a',
            miNombre: 'Ana',
            partnerName: 'Beto',
            miCumple: '12-11',
            hoy: DateTime(2026, 12, 11),
            planes: [cena],
            onAgregar: (d) => agregado = d,
            onEditar: (p) => editado = p,
          ),
        ),
      );
      expect(find.text('Diciembre 2026'), findsOneWidget);
      expect(find.text('Hoy, viernes 11 de diciembre'), findsOneWidget);
      expect(find.text('Tu cumpleaños'), findsOneWidget);

      await t.tap(find.byKey(const ValueKey('dia-24')));
      await t.pump();
      expect(find.text('Jueves 24 de diciembre'), findsOneWidget);
      expect(find.text('Cena juntos'), findsOneWidget);
      expect(find.text('20:00 · Cita · llevar flores'), findsOneWidget);
      await t.tap(find.text('Cena juntos'));
      expect(editado?.id, 'p1');

      await t.tap(find.text('Agregar plan'));
      expect(agregado, DateTime(2026, 12, 24));

      await t.tap(find.byKey(const ValueKey('dia-23')));
      await t.pump();
      expect(find.textContaining('No hay nada este día'), findsOneWidget);
    });

    testWidgets('cambia de mes y vuelve a hoy', (t) async {
      await t.binding.setSurfaceSize(const Size(420, 1100));
      await t.pumpWidget(
        app(
          CalendarioView(
            uid: 'a',
            miNombre: 'Ana',
            partnerName: 'Beto',
            hoy: DateTime(2026, 12, 11),
            onAgregar: (_) {},
            onEditar: (_) {},
          ),
        ),
      );
      await t.tap(find.byTooltip('Mes siguiente'));
      await t.pump();
      expect(find.text('Enero 2027'), findsOneWidget);
      expect(find.text('Año Nuevo'), findsOneWidget);
      await t.tap(find.text('Hoy'));
      await t.pump();
      expect(find.text('Diciembre 2026'), findsOneWidget);
    });

    testWidgets('la cuenta regresiva del inicio', (t) async {
      await t.pumpWidget(
        app(
          Scaffold(
            body: PlanCercano(
              plan: plan(titulo: 'Nos vemos', en: DateTime(2026, 12, 31)),
              ahora: DateTime(2026, 12, 11, 10),
              onTap: () {},
            ),
          ),
        ),
      );
      expect(find.text('Faltan 20 días'), findsOneWidget);
      expect(find.text('Nos vemos'), findsOneWidget);
    });
  });
}
