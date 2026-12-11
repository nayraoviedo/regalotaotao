import 'package:material_ui/material_ui.dart';

import '../../models/app_user.dart';
import '../../models/carta.dart';
import '../../models/note.dart';
import '../../models/couple.dart';
import '../../services/calendario_service.dart';
import '../../services/capsula_service.dart';
import '../../services/cartas_service.dart';
import '../../services/notes_service.dart';
import '../../theme.dart';
import '../../widgets/doodle.dart';
import '../../widgets/texto_doodle.dart';
import 'editar_plan.dart';

/// "Nuestro calendario": sus planes con fecha y las fechas que la app ya
/// conoce (cumpleaños, aniversario, fiestas, cartas, cápsulas y
/// recordatorios de las notas de los dos).
class CalendarioScreen extends StatelessWidget {
  const CalendarioScreen({
    super.key,
    required this.me,
    required this.couple,
    this.partner,
  });

  final AppUser me;
  final Couple couple;
  final AppUser? partner;

  @override
  Widget build(BuildContext context) {
    final c = couple.id;
    return StreamBuilder<List<Plan>>(
      stream: CalendarioService.instance.watchPlanes(c),
      builder: (context, planes) => StreamBuilder<List<Capsula>>(
        stream: CapsulaService.instance.watch(c),
        builder: (context, capsulas) => StreamBuilder<List<Carta>>(
          stream: CartasService.instance.watch(c),
          builder: (context, cartas) => StreamBuilder<List<Note>>(
            stream: NotesService.instance.watchShared(c),
            builder: (context, notas) => CalendarioView(
              uid: me.uid,
              miNombre: me.name,
              partnerName: partner?.name ?? 'Tu pareja',
              miCumple: me.cumple,
              suCumple: partner?.cumple,
              inicioPareja: couple.startDate,
              planes: planes.data ?? const [],
              capsulas: capsulas.data ?? const [],
              cartas: cartas.data ?? const [],
              notas: notas.data ?? const [],
              onAgregar: (dia) => _agregar(context, dia),
              onEditar: (p) => _editar(context, p),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _agregar(BuildContext context, DateTime dia) async {
    final r = await abrirEditorPlan(context, dia: dia);
    if (r == null || r.borrar || !context.mounted) return;
    await _guardar(
      context,
      () => CalendarioService.instance.crear(couple.id, me.uid, r.datos),
    );
  }

  Future<void> _editar(BuildContext context, Plan p) async {
    final r = await abrirEditorPlan(context, plan: p, dia: p.dia);
    if (r == null) return;
    if (!context.mounted) return;
    await _guardar(
      context,
      () => r.borrar
          ? CalendarioService.instance.borrar(couple.id, p.id)
          : CalendarioService.instance.editar(couple.id, p.id, r.datos),
    );
  }

  Future<void> _guardar(
    BuildContext context,
    Future<void> Function() accion,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await accion();
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No se pudo guardar, intenta otra vez')),
      );
    }
  }
}

/// El calendario sin Firebase (así se puede probar).
class CalendarioView extends StatefulWidget {
  const CalendarioView({
    super.key,
    required this.uid,
    required this.miNombre,
    required this.partnerName,
    required this.onAgregar,
    required this.onEditar,
    this.miCumple,
    this.suCumple,
    this.inicioPareja,
    this.planes = const [],
    this.capsulas = const [],
    this.cartas = const [],
    this.notas = const [],
    this.hoy,
  });

  final String uid;
  final String miNombre;
  final String partnerName;
  final String? miCumple;
  final String? suCumple;
  final DateTime? inicioPareja;
  final List<Plan> planes;
  final List<Capsula> capsulas;
  final List<Carta> cartas;
  final List<Note> notas;
  final ValueChanged<DateTime> onAgregar;
  final ValueChanged<Plan> onEditar;

  /// Solo para pruebas; por defecto es hoy.
  final DateTime? hoy;

  @override
  State<CalendarioView> createState() => _CalendarioViewState();
}

class _CalendarioViewState extends State<CalendarioView> {
  late final DateTime _hoy = _soloDia(widget.hoy ?? DateTime.now());
  late DateTime _mes = DateTime(_hoy.year, _hoy.month);
  late DateTime _elegido = _hoy;

  static DateTime _soloDia(DateTime d) => DateTime(d.year, d.month, d.day);

  void _moverMes(int n) => setState(() {
    _mes = DateTime(_mes.year, _mes.month + n);
    // Al cambiar de mes se elige el día 1 (o hoy, si es este mes).
    _elegido = _mes.year == _hoy.year && _mes.month == _hoy.month ? _hoy : _mes;
  });

  void _irAHoy() => setState(() {
    _mes = DateTime(_hoy.year, _hoy.month);
    _elegido = _hoy;
  });

  @override
  Widget build(BuildContext context) {
    final eventos = Calendario.delMes(
      _mes.year,
      _mes.month,
      uid: widget.uid,
      miNombre: widget.miNombre,
      partnerName: widget.partnerName,
      miCumple: widget.miCumple,
      suCumple: widget.suCumple,
      inicioPareja: widget.inicioPareja,
      planes: widget.planes,
      capsulas: widget.capsulas,
      cartas: widget.cartas,
      notas: widget.notas,
    );
    final porDia = <int, List<EventoCalendario>>{};
    for (final e in eventos) {
      (porDia[e.dia.day] ??= []).add(e);
    }
    final delDia = porDia[_elegido.day] ?? const <EventoCalendario>[];
    final esEsteMes = _mes.year == _hoy.year && _mes.month == _hoy.month;

    return Scaffold(
      backgroundColor: AppTheme.crema,
      appBar: AppBar(
        title: const Text('Nuestro calendario'),
        actions: [
          if (!esEsteMes || _elegido != _hoy)
            TextButton(onPressed: _irAHoy, child: const Text('Hoy')),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.azul,
        foregroundColor: AppTheme.crema,
        onPressed: () => widget.onAgregar(_elegido),
        icon: Doodle(Icons.add, color: AppTheme.crema),
        label: const Text('Agregar plan'),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
              children: [
                _CabeceraMes(
                  mes: _mes,
                  onAnterior: () => _moverMes(-1),
                  onSiguiente: () => _moverMes(1),
                ),
                const SizedBox(height: 6),
                _Cuadricula(
                  mes: _mes,
                  hoy: _hoy,
                  elegido: _elegido,
                  porDia: porDia,
                  onElegir: (d) => setState(() => _elegido = d),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    _elegido == _hoy
                        ? 'Hoy, ${Calendario.fechaLarga(_elegido)}'
                        : _mayuscula(Calendario.fechaLarga(_elegido)),
                    style: TextStyle(
                      color: AppTheme.azul,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                if (delDia.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 8,
                    ),
                    child: Text(
                      'No hay nada este día. Toca "Agregar plan" para '
                      'organizar algo con ${widget.partnerName}.',
                      style: const TextStyle(
                        color: AppTheme.gris,
                        fontSize: 14,
                      ),
                    ),
                  )
                else
                  for (final e in delDia)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _TarjetaEvento(
                        evento: e,
                        onTap: e.plan == null
                            ? null
                            : () => widget.onEditar(e.plan!),
                      ),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _mayuscula(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

class _CabeceraMes extends StatelessWidget {
  const _CabeceraMes({
    required this.mes,
    required this.onAnterior,
    required this.onSiguiente,
  });

  final DateTime mes;
  final VoidCallback onAnterior;
  final VoidCallback onSiguiente;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton(
        tooltip: 'Mes anterior',
        onPressed: onAnterior,
        icon: Transform.flip(
          flipX: true,
          child: Doodle(Icons.chevron_right, color: AppTheme.azul),
        ),
      ),
      Expanded(
        child: Text(
          '${Calendario.meses[mes.month - 1]} ${mes.year}',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Manuscrita',
            color: AppTheme.azul,
            fontSize: 28,
          ),
        ),
      ),
      IconButton(
        tooltip: 'Mes siguiente',
        onPressed: onSiguiente,
        icon: Doodle(Icons.chevron_right, color: AppTheme.azul),
      ),
    ],
  );
}

class _Cuadricula extends StatelessWidget {
  const _Cuadricula({
    required this.mes,
    required this.hoy,
    required this.elegido,
    required this.porDia,
    required this.onElegir,
  });

  final DateTime mes;
  final DateTime hoy;
  final DateTime elegido;
  final Map<int, List<EventoCalendario>> porDia;
  final ValueChanged<DateTime> onElegir;

  @override
  Widget build(BuildContext context) {
    final dias = DateTime(mes.year, mes.month + 1, 0).day;
    // La semana empieza el lunes.
    final hueco = DateTime(mes.year, mes.month).weekday - 1;
    final filas = ((hueco + dias) / 7).ceil();
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          Row(
            children: [
              for (final d in Calendario.diasSemana)
                Expanded(
                  child: Text(
                    d,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppTheme.gris,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          for (var f = 0; f < filas; f++)
            Row(
              children: [
                for (var c = 0; c < 7; c++)
                  Expanded(child: _celda(f * 7 + c - hueco + 1, dias)),
              ],
            ),
        ],
      ),
    );
  }

  Widget _celda(int n, int dias) {
    if (n < 1 || n > dias) return const SizedBox(height: 56);
    final dia = DateTime(mes.year, mes.month, n);
    final esHoy = dia == hoy;
    final esElegido = dia == elegido;
    final eventos = porDia[n] ?? const <EventoCalendario>[];
    return Semantics(
      button: true,
      selected: esElegido,
      label: '$n, ${eventos.length} cosas',
      child: InkWell(
        key: ValueKey('dia-$n'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => onElegir(dia),
        child: SizedBox(
          height: 56,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: esElegido ? AppTheme.azul : null,
                  shape: BoxShape.circle,
                  border: esHoy && !esElegido
                      ? Border.all(color: AppTheme.amarillo, width: 2.5)
                      : null,
                ),
                child: Text(
                  '$n',
                  style: TextStyle(
                    color: esElegido ? AppTheme.crema : AppTheme.azul,
                    fontSize: 14,
                    fontWeight: esHoy || esElegido
                        ? FontWeight.w800
                        : FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              SizedBox(
                height: 16,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final e in eventos.take(2))
                      _Dibujito(evento: e, size: 14),
                    if (eventos.length > 2)
                      Container(
                        width: 5,
                        height: 5,
                        margin: const EdgeInsets.only(left: 1),
                        decoration: BoxDecoration(
                          color: AppTheme.amarillo,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// El dibujito de un evento (doodle, emoji dibujado o PNG propio).
class _Dibujito extends StatelessWidget {
  const _Dibujito({required this.evento, required this.size});

  final EventoCalendario evento;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (evento.imagen case final ruta?) {
      return Image.asset(
        ruta,
        width: size,
        height: size,
        errorBuilder: (_, _, _) => SizedBox(width: size),
      );
    }
    if (evento.emoji case final e?) return EmojiDoodle(e, size: size);
    return Doodle(evento.icono, color: AppTheme.azul, size: size);
  }
}

class _TarjetaEvento extends StatelessWidget {
  const _TarjetaEvento({required this.evento, this.onTap});

  final EventoCalendario evento;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final plan = evento.plan;
    final especial = plan?.especial ?? false;
    return Material(
      color: especial ? AppTheme.azul : Colors.white.withValues(alpha: 0.92),
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppTheme.amarillo.withValues(
                    alpha: especial ? 0.9 : 0.3,
                  ),
                  shape: BoxShape.circle,
                ),
                child: _Dibujito(evento: evento, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      evento.titulo,
                      style: TextStyle(
                        color: especial ? AppTheme.crema : AppTheme.azul,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (_detalle() case final d?)
                      Text(
                        d,
                        style: TextStyle(
                          color: especial ? AppTheme.amarillo : AppTheme.gris,
                          fontSize: 13,
                        ),
                      ),
                  ],
                ),
              ),
              if (onTap != null)
                Doodle(
                  Icons.edit,
                  color: especial ? AppTheme.crema : AppTheme.gris,
                  size: 20,
                ),
            ],
          ),
        ),
      ),
    );
  }

  String? _detalle() {
    final partes = [?evento.detalle, ?evento.plan?.nota];
    if (partes.isEmpty) return null;
    return partes.join(' · ');
  }
}

/// Tarjeta del inicio con la cuenta regresiva del próximo plan.
class PlanCercano extends StatelessWidget {
  const PlanCercano({
    super.key,
    required this.plan,
    required this.onTap,
    this.ahora,
  });

  final Plan plan;
  final VoidCallback onTap;

  /// Solo para pruebas.
  final DateTime? ahora;

  @override
  Widget build(BuildContext context) {
    final ahora = this.ahora ?? DateTime.now();
    final faltan = Plan.faltan(plan.dia, ahora);
    final cuando = plan.todoElDia
        ? Calendario.fechaLarga(plan.dia)
        : '${Calendario.fechaLarga(plan.dia)}, ${Calendario.hora(plan.en)}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppTheme.azul,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                Doodle(plan.tipo.icono, color: AppTheme.crema, size: 34),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        faltan,
                        style: TextStyle(
                          color: AppTheme.amarillo,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        plan.titulo,
                        style: TextStyle(
                          color: AppTheme.crema,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        cuando,
                        style: TextStyle(
                          color: AppTheme.crema.withValues(alpha: 0.85),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                Doodle(Icons.chevron_right, color: AppTheme.crema, size: 22),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tarjeta de "Nosotros" que abre el calendario.
class CalendarioAcceso extends StatelessWidget {
  const CalendarioAcceso({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white.withValues(alpha: 0.92),
    borderRadius: BorderRadius.circular(24),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Row(
          children: [
            Doodle(Icons.edit_calendar, color: AppTheme.azul, size: 44),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Nuestro calendario',
                    style: TextStyle(
                      color: AppTheme.azul,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Sus planes, cumpleaños y fechas especiales',
                    style: TextStyle(color: AppTheme.gris, fontSize: 13.5),
                  ),
                ],
              ),
            ),
            const Doodle(Icons.chevron_right, color: AppTheme.gris, size: 22),
          ],
        ),
      ),
    ),
  );
}

/// La cuenta regresiva del próximo plan en el inicio (nada si no hay).
class PlanCercanoInicio extends StatefulWidget {
  const PlanCercanoInicio({
    super.key,
    required this.coupleId,
    required this.onTap,
  });

  final String coupleId;
  final VoidCallback onTap;

  @override
  State<PlanCercanoInicio> createState() => _PlanCercanoInicioState();
}

class _PlanCercanoInicioState extends State<PlanCercanoInicio> {
  late final _planes = CalendarioService.instance.watchPlanes(widget.coupleId);

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Plan>>(
    stream: _planes,
    builder: (context, s) {
      final p = Plan.proximo(s.data ?? const [], DateTime.now());
      if (p == null) return const SizedBox.shrink();
      return PlanCercano(plan: p, onTap: widget.onTap);
    },
  );
}
