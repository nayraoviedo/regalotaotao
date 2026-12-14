import 'package:material_ui/material_ui.dart';

import '../../models/app_user.dart';
import '../../models/couple.dart';
import '../../services/mas_juegos_service.dart';
import '../../theme.dart';
import 'festejo.dart';

/// Cuatro en línea, con Firebase.
class CuatroScreen extends StatefulWidget {
  const CuatroScreen({
    super.key,
    required this.me,
    required this.couple,
    this.partner,
  });

  final AppUser me;
  final Couple couple;
  final AppUser? partner;

  @override
  State<CuatroScreen> createState() => _CuatroScreenState();
}

class _CuatroScreenState extends State<CuatroScreen> {
  final _svc = MasJuegosService.instance;
  final _cobradas = <String>{};
  late final _stream = _svc.watchCuatro(widget.couple.id);

  void _alVer(List<Cuatro> partidas) {
    final uid = widget.me.uid;
    final p = partidas.firstOrNull;
    if (p == null || !p.puedeCobrar(uid) || !_cobradas.add(p.id)) return;
    _svc
        .cobrarCuatro(widget.couple.id, uid, p.id)
        .then(
          (n) {
            if (!mounted) return;
            festejarJuntos(
              context,
              coupleId: widget.couple.id,
              uid: uid,
              titulo: p.ganador == null
                  ? '¡Empate!'
                  : p.ganador == uid
                  ? '¡Ganaste!'
                  : '¡Qué partida!',
              ganado: n,
            );
          },
          onError: (_) {
            _cobradas.remove(p.id);
          },
        );
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Cuatro>>(
    stream: _stream,
    builder: (context, snap) {
      if (snap.data case final l?) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _alVer(l));
      }
      return CuatroView(
        partidas: snap.data,
        yo: widget.me.uid,
        pareja: widget.partner?.name ?? 'Tu pareja',
        onNueva: () => _svc.nuevaCuatro(widget.couple.id, widget.me.uid),
        onJugar: (p, col) =>
            _svc.jugarCuatro(widget.couple.id, widget.me.uid, p.id, col),
      );
    },
  );
}

/// Cuatro en línea sin Firebase (pruebas y capturas).
class CuatroView extends StatefulWidget {
  const CuatroView({
    super.key,
    required this.partidas,
    required this.yo,
    required this.pareja,
    required this.onNueva,
    required this.onJugar,
  });

  /// La primera es la más nueva. Null mientras carga.
  final List<Cuatro>? partidas;
  final String yo;
  final String pareja;
  final Future<void> Function() onNueva;
  final Future<void> Function(Cuatro partida, int columna) onJugar;

  @override
  State<CuatroView> createState() => _CuatroViewState();
}

class _CuatroViewState extends State<CuatroView> {
  bool _ocupado = false;

  void _aviso(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t)));

  Future<void> _hacer(Future<void> Function() f) async {
    setState(() => _ocupado = true);
    try {
      await f();
    } catch (_) {
      _aviso('No se pudo guardar. Prueba otra vez.');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final partidas = widget.partidas;
    return Scaffold(
      backgroundColor: AppTheme.crema,
      appBar: AppBar(
        title: const Text(
          'Cuatro en línea',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: partidas == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: _contenido(partidas),
              ),
      ),
    );
  }

  List<Widget> _contenido(List<Cuatro> partidas) {
    final yo = widget.yo;
    final pareja = widget.pareja;
    final p = partidas.firstOrNull;
    final nueva = FilledButton(
      key: const Key('cuatro-nueva'),
      onPressed: _ocupado ? null : () => _hacer(widget.onNueva),
      style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
      child: Text(p == null ? '¡Empezar!' : 'Otra partida'),
    );
    if (p == null) {
      return [
        const _Titulo('Junta cuatro gatitos seguidos'),
        const _Texto(
          'Por turnos, cada uno suelta un gatito en una columna. Gana quien '
          'junta cuatro en línea: de lado, de arriba abajo o en diagonal. '
          'Quien empieza juega con el gatito naranja.',
        ),
        const SizedBox(height: 16),
        nueva,
      ];
    }
    final yoNaranja = p.por == yo;
    final String titulo;
    final String texto;
    if (p.terminada) {
      titulo = p.ganador == null
          ? '¡Empate! Se llenó el tablero'
          : p.ganador == yo
          ? '¡Ganaste!'
          : '¡Ganó $pareja!';
      texto = 'Fue una partida de ${p.jugadas.length} jugadas.';
    } else if (p.teToca(yo)) {
      titulo = '¡Te toca!';
      texto = 'Toca una columna para soltar tu gatito.';
    } else {
      titulo = 'Le toca a $pareja';
      texto = 'Te avisamos cuando juegue.';
    }
    final (mias, suyas, empates) = Cuatro.marcador(partidas, yo);
    return [
      _Titulo(titulo),
      _Texto(texto),
      const SizedBox(height: 10),
      Row(
        children: [
          _Ficha(naranja: yoNaranja, size: 22),
          const SizedBox(width: 6),
          const Text('Tú', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(width: 18),
          _Ficha(naranja: !yoNaranja, size: 22),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              pareja,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      _Tablero(
        partida: p,
        onColumna: !_ocupado && p.teToca(yo)
            ? (c) => p.cabe(c) ? _hacer(() => widget.onJugar(p, c)) : null
            : null,
      ),
      const SizedBox(height: 16),
      if (p.terminada)
        nueva
      else
        TextButton(
          onPressed: _ocupado ? null : () => _hacer(widget.onNueva),
          child: const Text('Dejar esta y empezar otra'),
        ),
      if (mias + suyas + empates > 0) ...[
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            'Partidas ganadas: tú $mias · $pareja $suyas'
            '${empates > 0 ? ' · empates $empates' : ''}',
            key: const Key('cuatro-marcador'),
            style: const TextStyle(color: AppTheme.gris),
          ),
        ),
      ],
    ];
  }
}

/// El tablero de 7 × 6. Se toca una columna para soltar la ficha.
class _Tablero extends StatelessWidget {
  const _Tablero({required this.partida, this.onColumna});

  final Cuatro partida;
  final void Function(int columna)? onColumna;

  @override
  Widget build(BuildContext context) {
    final t = partida.tablero;
    final gana = {...?partida.ganadora};
    return AspectRatio(
      aspectRatio: Cuatro.columnas / Cuatro.filas,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: AppTheme.azul,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            for (var c = 0; c < Cuatro.columnas; c++)
              Expanded(
                child: GestureDetector(
                  key: Key('cuatro-col-$c'),
                  behavior: HitTestBehavior.opaque,
                  onTap: onColumna == null ? null : () => onColumna!(c),
                  child: Column(
                    children: [
                      for (var f = Cuatro.filas - 1; f >= 0; f--)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: _Hueco(
                              ficha: t[f][c],
                              resaltada: gana.contains((f, c)),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Hueco extends StatelessWidget {
  const _Hueco({required this.ficha, this.resaltada = false});
  final int ficha;
  final bool resaltada;

  @override
  Widget build(BuildContext context) => Center(
    child: AspectRatio(
      aspectRatio: 1,
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppTheme.crema,
          border: resaltada
              ? Border.all(color: AppTheme.amarillo, width: 3)
              : null,
        ),
        child: ficha == 0
            ? null
            : Padding(
                padding: const EdgeInsets.all(2),
                child: _Ficha(naranja: ficha == 1),
              ),
      ),
    ),
  );
}

/// Una ficha: la carita de un gatito, naranja o blanco.
class _Ficha extends StatelessWidget {
  const _Ficha({required this.naranja, this.size});
  final bool naranja;
  final double? size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size ?? double.infinity,
    height: size ?? double.infinity,
    child: CustomPaint(painter: _CaritaGato(naranja)),
  );
}

class _CaritaGato extends CustomPainter {
  _CaritaGato(this.naranja);
  final bool naranja;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = Offset(size.width / 2, size.height / 2 + s * 0.06);
    final r = s * 0.40;
    final pelo = naranja ? const Color(0xFFF2A65A) : const Color(0xFFFAF7F2);
    final borde = naranja ? const Color(0xFFD9813A) : const Color(0xFF9AA0AE);
    final oreja = naranja ? pelo : const Color(0xFF8E94A3);
    final relleno = Paint()..color = pelo;
    final linea = Paint()
      ..color = borde
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.05;
    for (final lado in [-1.0, 1.0]) {
      final o = Path()
        ..moveTo(c.dx + lado * r * 0.95, c.dy - r * 0.15)
        ..lineTo(c.dx + lado * r * 0.80, c.dy - r * 1.25)
        ..lineTo(c.dx + lado * r * 0.20, c.dy - r * 0.85)
        ..close();
      canvas
        ..drawPath(o, Paint()..color = oreja)
        ..drawPath(o, linea);
    }
    canvas
      ..drawCircle(c, r, relleno)
      ..drawCircle(c, r, linea);
    final ojo = Paint()..color = const Color(0xFF2B2B2B);
    canvas
      ..drawCircle(c + Offset(-r * 0.38, -r * 0.05), s * 0.055, ojo)
      ..drawCircle(c + Offset(r * 0.38, -r * 0.05), s * 0.055, ojo)
      ..drawCircle(
        c + Offset(0, r * 0.22),
        s * 0.035,
        Paint()..color = const Color(0xFFE88A7A),
      );
  }

  @override
  bool shouldRepaint(_CaritaGato old) => old.naranja != naranja;
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 4),
    child: Text(
      texto,
      key: const Key('cuatro-titulo'),
      style: TextStyle(
        color: AppTheme.azul,
        fontSize: 20,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _Texto extends StatelessWidget {
  const _Texto(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => Text(
    texto,
    style: const TextStyle(color: AppTheme.gris, fontSize: 14.5, height: 1.35),
  );
}
