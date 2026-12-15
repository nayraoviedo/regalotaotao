import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import 'capsula.dart';
import 'carta.dart';
import 'celebracion.dart';
import 'fechas.dart';
import 'festividades.dart';
import 'note.dart';

/// Qué tipo de plan es (decide su dibujito).
enum TipoPlan {
  vernos('Nos vemos', Icons.favorite),
  cita('Cita', Icons.restaurant),
  llamada('Videollamada', Icons.forum_outlined),
  viaje('Viaje', Icons.flight_takeoff),
  peli('Ver algo juntos', Icons.movie_outlined),
  otro('Otro', Icons.star_rounded);

  const TipoPlan(this.nombre, this.icono);

  final String nombre;
  final IconData icono;

  static TipoPlan deId(String? id) =>
      values.firstWhere((t) => t.name == id, orElse: () => TipoPlan.otro);
}

/// Un plan con fecha que crea uno de los dos (`couples/{id}/planes/{id}`).
///
/// Si es de todo el día, [en] se guarda como la medianoche UTC de ese día
/// (ver [fechaParaGuardar]) para que sea el mismo día en los dos celulares.
/// Si tiene hora, [en] es el momento exacto y cada celular lo muestra en
/// su propia hora.
class Plan {
  const Plan({
    required this.id,
    required this.titulo,
    required this.tipo,
    required this.en,
    required this.creadoPor,
    this.todoElDia = false,
    this.especial = false,
    this.nota,
  });

  static const maxTitulo = 60;
  static const maxNota = 200;

  /// Hora del aviso de un plan de todo el día (hora del celular de quien
  /// lo guarda).
  static const horaAvisoTodoElDia = 9;

  final String id;
  final String titulo;
  final TipoPlan tipo;

  /// Ya convertido: para todo el día, la medianoche local de ese día; con
  /// hora, el momento en la hora de este celular.
  final DateTime en;
  final bool todoElDia;

  /// Sale en la cuenta regresiva del inicio.
  final bool especial;
  final String? nota;
  final String creadoPor;

  DateTime get dia => DateTime(en.year, en.month, en.day);

  /// Ya pasó (los de todo el día pasan cuando termina ese día).
  bool pasado(DateTime ahora) => todoElDia
      ? !ahora.isBefore(DateTime(dia.year, dia.month, dia.day + 1))
      : en.isBefore(ahora);

  /// Cuándo avisar a los dos: una hora antes, o ese día a las 9 si es de
  /// todo el día. `null` si ya pasó.
  static DateTime? avisoPara(DateTime en, bool todoElDia, DateTime ahora) {
    final aviso = todoElDia
        ? DateTime(en.year, en.month, en.day, horaAvisoTodoElDia)
        : en.subtract(const Duration(hours: 1));
    if (aviso.isAfter(ahora)) return aviso;
    if (!todoElDia && en.isAfter(ahora)) return en;
    return null;
  }

  /// Lo que se guarda en Firestore (sin `creadoPor` ni `createdAt`).
  static Map<String, Object?> datos({
    required String titulo,
    required TipoPlan tipo,
    required DateTime en,
    required bool todoElDia,
    required bool especial,
    String? nota,
    DateTime? ahora,
  }) {
    final aviso = avisoPara(en, todoElDia, ahora ?? DateTime.now());
    final n = nota?.trim();
    return {
      'titulo': titulo.trim(),
      'tipo': tipo.name,
      'en': Timestamp.fromDate(todoElDia ? fechaParaGuardar(en) : en),
      'todoElDia': todoElDia,
      'especial': especial,
      'nota': n == null || n.isEmpty ? null : n,
      'avisarEn': aviso == null ? null : Timestamp.fromDate(aviso),
    };
  }

  static Plan? fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data();
    final t = m?['en'];
    if (m == null || t is! Timestamp) return null;
    final todoElDia = m['todoElDia'] == true;
    return Plan(
      id: d.id,
      titulo: m['titulo'] as String? ?? 'Plan',
      tipo: TipoPlan.deId(m['tipo'] as String?),
      en: todoElDia ? fechaGuardada(t.toDate()) : t.toDate(),
      todoElDia: todoElDia,
      especial: m['especial'] == true,
      nota: m['nota'] as String?,
      creadoPor: m['creadoPor'] as String? ?? '',
    );
  }

  /// El plan especial más cercano que todavía no pasó; si no hay ninguno,
  /// cualquier plan de los próximos 7 días.
  static Plan? proximo(List<Plan> planes, DateTime ahora) {
    final futuros = [
      for (final p in planes)
        if (!p.pasado(ahora)) p,
    ]..sort((a, b) => a.en.compareTo(b.en));
    for (final p in futuros) {
      if (p.especial) return p;
    }
    final hoy = DateTime(ahora.year, ahora.month, ahora.day);
    for (final p in futuros) {
      if (diasEntre(hoy, p.dia) <= 7) return p;
    }
    return null;
  }

  /// "¡Es hoy!", "Mañana" o "Faltan N días".
  static String faltan(DateTime dia, DateTime ahora) {
    final n = diasEntre(ahora, dia);
    if (n <= 0) return '¡Es hoy!';
    if (n == 1) return 'Mañana';
    return 'Faltan $n días';
  }
}

/// De dónde sale lo que se ve en un día del calendario.
enum TipoEvento {
  plan,
  cumple,
  aniversario,
  hito,
  fiesta,
  carta,
  capsula,
  recordatorio,
}

/// Algo que pasa un día: un plan de ustedes o una fecha que la app ya
/// conoce (cumpleaños, aniversario, fiestas, cartas, cápsulas…).
class EventoCalendario {
  const EventoCalendario({
    required this.dia,
    required this.titulo,
    required this.tipo,
    this.detalle,
    this.emoji,
    this.icono,
    this.imagen,
    this.plan,
    this.hora,
  });

  final DateTime dia;
  final String titulo;
  final String? detalle;
  final TipoEvento tipo;

  /// Dibujito: un emoji de [EmojiDoodle] o un ícono de [Doodle].
  final String? emoji;
  final IconData? icono;

  /// O un dibujo propio (ruta del PNG).
  final String? imagen;

  /// Para los planes (se pueden editar).
  final Plan? plan;

  /// Para ordenar los que tienen hora.
  final DateTime? hora;
}

/// Junta todo lo que pasa en un mes.
class Calendario {
  static const meses = [
    'Enero',
    'Febrero',
    'Marzo',
    'Abril',
    'Mayo',
    'Junio',
    'Julio',
    'Agosto',
    'Septiembre',
    'Octubre',
    'Noviembre',
    'Diciembre',
  ];

  static const diasSemana = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];

  /// Un día y mes en el año [anio]; el 29 de febrero cae el 28 si el año
  /// no es bisiesto.
  static DateTime mismoDia(int anio, int mes, int dia) {
    final d = DateTime(anio, mes, dia);
    return d.month == mes ? d : DateTime(anio, mes + 1, 0);
  }

  /// Todo lo que pasa en el mes, ordenado por día (y hora).
  static List<EventoCalendario> delMes(
    int anio,
    int mes, {
    required String uid,
    required String miNombre,
    required String partnerName,
    String? miCumple,
    String? suCumple,
    DateTime? inicioPareja,
    List<Plan> planes = const [],
    List<Capsula> capsulas = const [],
    List<Carta> cartas = const [],
    List<Note> notas = const [],
  }) {
    final eventos = <EventoCalendario>[];
    bool enMes(DateTime d) => d.year == anio && d.month == mes;

    for (final p in planes) {
      if (!enMes(p.dia)) continue;
      eventos.add(
        EventoCalendario(
          dia: p.dia,
          titulo: p.titulo,
          detalle: p.todoElDia
              ? p.tipo.nombre
              : '${hora(p.en)} · ${p.tipo.nombre}',
          tipo: TipoEvento.plan,
          icono: p.tipo.icono,
          plan: p,
          hora: p.todoElDia ? null : p.en,
        ),
      );
    }

    for (final (nombre, cumple, mio) in [
      (miNombre, miCumple, true),
      (partnerName, suCumple, false),
    ]) {
      final md = Cumple.parse(cumple);
      if (md == null || md.$1 != mes) continue;
      eventos.add(
        EventoCalendario(
          dia: mismoDia(anio, md.$1, md.$2),
          titulo: mio ? 'Tu cumpleaños' : 'Cumpleaños de $nombre',
          tipo: TipoEvento.cumple,
          emoji: '🎂',
        ),
      );
    }

    if (inicioPareja != null) {
      final inicio = DateTime(
        inicioPareja.year,
        inicioPareja.month,
        inicioPareja.day,
      );
      final anios = anio - inicio.year;
      if (inicio.month == mes && anios > 0) {
        eventos.add(
          EventoCalendario(
            dia: mismoDia(anio, mes, inicio.day),
            titulo: anios == 1
                ? 'Su primer aniversario'
                : 'Sus $anios años juntos',
            tipo: TipoEvento.aniversario,
            emoji: '💍',
          ),
        );
      }
      // Cada 100 días juntos.
      final primero = DateTime(anio, mes, 1);
      final ultimo = DateTime(anio, mes + 1, 0);
      for (
        var d = primero;
        !d.isAfter(ultimo);
        d = DateTime(d.year, d.month, d.day + 1)
      ) {
        final n = diasEntre(inicio, d);
        if (n > 0 && n % 100 == 0) {
          eventos.add(
            EventoCalendario(
              dia: d,
              titulo: '$n días juntos',
              tipo: TipoEvento.hito,
              emoji: '🎉',
            ),
          );
        }
      }
    }

    for (final f in Festividad.values) {
      if (f == Festividad.aniversario) continue;
      final d = f.dia(anio);
      if (d == null || !enMes(d)) continue;
      eventos.add(
        EventoCalendario(
          dia: DateTime(d.year, d.month, d.day),
          titulo: f.nombre,
          tipo: TipoEvento.fiesta,
          emoji: f.emoji,
        ),
      );
    }

    for (final c in cartas) {
      final d = c.fiestaDia;
      if (d == null || c.abierta || !enMes(d)) continue;
      final paraMi = c.to == uid;
      eventos.add(
        EventoCalendario(
          dia: DateTime(d.year, d.month, d.day),
          titulo: paraMi
              ? 'Se abre una carta de $partnerName'
              : 'Se abre tu carta para $partnerName',
          detalle: c.fiesta?.nombre,
          tipo: TipoEvento.carta,
          emoji: '💌',
        ),
      );
    }

    for (final c in capsulas) {
      if (!enMes(c.abrirEl)) continue;
      eventos.add(
        EventoCalendario(
          dia: DateTime(c.abrirEl.year, c.abrirEl.month, c.abrirEl.day),
          titulo: 'Se abre «${c.titulo}»',
          detalle: 'Cápsula del tiempo',
          tipo: TipoEvento.capsula,
          imagen: 'assets/capsula/frasco_cerrado.png',
        ),
      );
    }

    for (final n in notas) {
      final r = n.recordatorio;
      if (r == null || !enMes(r)) continue;
      final titulo = [n.title, n.text, n.items?.firstOrNull?.texto]
          .whereType<String>()
          .map((t) => t.trim())
          .firstWhere((t) => t.isNotEmpty, orElse: () => 'Una nota');
      eventos.add(
        EventoCalendario(
          dia: DateTime(r.year, r.month, r.day),
          titulo: titulo.length > 60 ? '${titulo.substring(0, 59)}…' : titulo,
          detalle: '${hora(r)} · Recordatorio de una nota',
          tipo: TipoEvento.recordatorio,
          emoji: '⏰',
          hora: r,
        ),
      );
    }

    eventos.sort((a, b) {
      final d = a.dia.compareTo(b.dia);
      if (d != 0) return d;
      // Primero los de todo el día, después por hora.
      if (a.hora == null || b.hora == null) {
        return (a.hora == null ? 0 : 1) - (b.hora == null ? 0 : 1);
      }
      return a.hora!.compareTo(b.hora!);
    });
    return eventos;
  }

  /// "09:05".
  static String hora(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  /// "sábado 14 de febrero".
  static String fechaLarga(DateTime d) {
    const dias = [
      'lunes',
      'martes',
      'miércoles',
      'jueves',
      'viernes',
      'sábado',
      'domingo',
    ];
    return '${dias[d.weekday - 1]} ${d.day} de ${meses[d.month - 1].toLowerCase()}';
  }
}
