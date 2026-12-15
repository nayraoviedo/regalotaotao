import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../models/casita.dart';
import '../../theme.dart';
import 'cocina_screen.dart';
import 'cuarto.dart';

/// Abre el minijuego del paso de [receta] (amasar, licuar…). Devuelve true
/// si lo terminó.
Future<bool> abrirPasoCocina(
  BuildContext context,
  Receta receta,
  String pareja, {
  String? intro,
}) async {
  final listo = await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      builder: (_) =>
          PasoCocinaScreen(receta: receta, pareja: pareja, intro: intro),
    ),
  );
  return listo ?? false;
}

/// Ayudar a cocinar lo que la pareja puso en la olla: un minijuego corto
/// según la receta. Al terminar vuelve con `true`.
class PasoCocinaScreen extends StatefulWidget {
  const PasoCocinaScreen({
    super.key,
    required this.receta,
    required this.pareja,
    this.intro,
  });

  final Receta receta;
  final String pareja;

  /// Lo que dice arriba (si no, "Beto puso … en la olla").
  final String? intro;

  @override
  State<PasoCocinaScreen> createState() => _PasoCocinaScreenState();
}

class _PasoCocinaScreenState extends State<PasoCocinaScreen>
    with TickerProviderStateMixin {
  PasoCocina get _paso => widget.receta.paso;

  /// Cuántas veces ya (toques, volteos, vueltas…).
  int _hechas = 0;
  bool get _listo => _hechas >= _paso.veces;

  /// Un mensajito chico debajo ("¡Casi!").
  String? _nota;

  /// Para que la masa / la tabla salten al tocarlas.
  late final _salto = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 160),
  );

  /// La flecha que va y viene para voltear.
  late final _flecha = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  /// Licuar: cuánto lleva (0 a 1) mientras se mantiene apretado.
  double _licuado = 0;
  Timer? _licuadora;

  /// Revolver: el ángulo de la cuchara y lo que lleva girado.
  double? _anguloAntes;
  double _cuchara = -math.pi / 2;
  double _girado = 0;

  /// Enrollar: cuáles ya cerró.
  final _cerrados = <int>{};

  /// Voltear: el panqueque gira al acertar.
  late final _giro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );

  static const zona = (0.38, 0.62);

  @override
  void initState() {
    super.initState();
    if (_paso == PasoCocina.voltear) _flecha.repeat(reverse: true);
  }

  @override
  void dispose() {
    _licuadora?.cancel();
    _salto.dispose();
    _flecha.dispose();
    _giro.dispose();
    super.dispose();
  }

  void _sumar([int n = 1]) {
    if (_listo) return;
    setState(() {
      _hechas = math.min(_paso.veces, _hechas + n);
      _nota = null;
    });
    _salto.forward(from: 0).then((_) {
      if (mounted) _salto.reverse();
    });
    if (_listo) {
      _flecha.stop();
      _licuadora?.cancel();
      Future<void>.delayed(const Duration(milliseconds: 900), () {
        if (mounted) Navigator.of(context).pop(true);
      });
    }
  }

  // --- Licuar -------------------------------------------------------------

  void _empezarLicuar() {
    if (_listo) return;
    _licuadora?.cancel();
    _licuadora = Timer.periodic(const Duration(milliseconds: 50), (_) {
      setState(() => _licuado = math.min(1, _licuado + 0.025));
      if (_licuado >= 1) _sumar();
    });
  }

  void _soltarLicuar() {
    _licuadora?.cancel();
    if (!_listo && _licuado > 0) {
      setState(() => _nota = 'Sigue apretando, ¡falta poquito!');
    }
  }

  // --- Voltear ------------------------------------------------------------

  void _voltear() {
    if (_listo || _giro.isAnimating) return;
    final v = _flecha.value;
    if (v >= zona.$1 && v <= zona.$2) {
      _giro.forward(from: 0);
      _sumar();
      if (!_listo) setState(() => _nota = '¡Bien! Una vez más.');
    } else {
      setState(() => _nota = '¡Casi! Espera a que esté en lo amarillo.');
    }
  }

  // --- Revolver -----------------------------------------------------------

  void _revolver(Offset p, Size tam) {
    final c = tam.center(Offset.zero);
    final a = math.atan2(p.dy - c.dy, p.dx - c.dx);
    final antes = _anguloAntes;
    _anguloAntes = a;
    if (antes == null || _listo) return;
    var d = a - antes;
    if (d > math.pi) d -= 2 * math.pi;
    if (d < -math.pi) d += 2 * math.pi;
    setState(() {
      _cuchara = a;
      _girado += d.abs();
    });
    final vueltas = (_girado / (2 * math.pi)).floor();
    if (vueltas > _hechas) _sumar(vueltas - _hechas);
  }

  // ------------------------------------------------------------------------

  Widget _zona() {
    final azul = AppTheme.azul;
    final amarillo = AppTheme.amarillo;
    const lado = 240.0;
    switch (_paso) {
      case PasoCocina.picar:
      case PasoCocina.amasar:
        return GestureDetector(
          key: const Key('paso-tocar'),
          onTap: _sumar,
          child: AnimatedBuilder(
            animation: _salto,
            builder: (_, _) => CustomPaint(
              size: const Size(lado, lado),
              painter: _paso == PasoCocina.amasar
                  ? _Masa(_hechas / _paso.veces, _salto.value, azul)
                  : _Tabla(_hechas, _paso.veces, _salto.value, azul),
            ),
          ),
        );
      case PasoCocina.licuar:
        return Column(
          children: [
            CustomPaint(
              size: const Size(lado, lado),
              painter: _Licuadora(_licuado, azul, amarillo),
            ),
            const SizedBox(height: 12),
            Listener(
              key: const Key('paso-licuar'),
              onPointerDown: (_) => _empezarLicuar(),
              onPointerUp: (_) => _soltarLicuar(),
              onPointerCancel: (_) => _soltarLicuar(),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: azul,
                  borderRadius: BorderRadius.circular(40),
                ),
                child: Text(
                  'Mantén apretado',
                  style: TextStyle(
                    color: AppTheme.crema,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        );
      case PasoCocina.voltear:
        return GestureDetector(
          key: const Key('paso-tocar'),
          onTap: _voltear,
          child: AnimatedBuilder(
            animation: Listenable.merge([_flecha, _giro]),
            builder: (_, _) => CustomPaint(
              size: const Size(lado, lado),
              painter: _Sarten(_flecha.value, _giro.value, azul, amarillo),
            ),
          ),
        );
      case PasoCocina.revolver:
        return GestureDetector(
          key: const Key('paso-olla'),
          onPanStart: (d) => _anguloAntes = null,
          onPanUpdate: (d) =>
              _revolver(d.localPosition, const Size(lado, lado)),
          child: CustomPaint(
            size: const Size(lado, lado),
            painter: _OllaRevolver(_cuchara, _girado, azul),
          ),
        );
      case PasoCocina.enrollar:
        return SizedBox(
          width: lado + 40,
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            runSpacing: 14,
            children: [
              for (var i = 0; i < _paso.veces; i++)
                GestureDetector(
                  key: Key('paso-rollo-$i'),
                  onTap: () {
                    if (_cerrados.add(i)) _sumar();
                  },
                  child: CustomPaint(
                    size: const Size(110, 90),
                    painter: _Rollito(_cerrados.contains(i), azul),
                  ),
                ),
            ],
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.receta;
    final paso = _paso;
    return Scaffold(
      backgroundColor: AppTheme.crema,
      appBar: AppBar(
        title: Text(
          '${paso.boton}: ${r.nombre}',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: ListView(
          // Al revolver, el dedo gira en la olla: que no se mueva la pantalla.
          physics: paso == PasoCocina.revolver
              ? const NeverScrollableScrollPhysics()
              : null,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Row(
              children: [
                SizedBox(
                  width: 52,
                  height: 48,
                  child: RecorteCasita(
                    capas: [Casita.asset('plato_${r.dibujo}')],
                    zona: CocinaView.zonaPlato,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.intro ??
                        '${widget.pareja} empezó a preparar ${r.nombre}. '
                            'Te toca ${paso.verbo} para que salga.',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              _listo ? '¡Listo! Ya sale…' : paso.instruccion,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.azul,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),
            Center(child: _zona()),
            const SizedBox(height: 16),
            _Puntos(hechas: _hechas, total: paso.veces),
            const SizedBox(height: 8),
            Text(
              _nota ?? '${_hechas.clamp(0, paso.veces)} de ${paso.veces}',
              key: const Key('paso-nota'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.gris),
            ),
          ],
        ),
      ),
    );
  }
}

class _Puntos extends StatelessWidget {
  const _Puntos({required this.hechas, required this.total});

  final int hechas;
  final int total;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (var i = 0; i < total; i++)
        Container(
          width: 12,
          height: 12,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: i < hechas ? AppTheme.amarillo : Colors.white,
            border: Border.all(color: AppTheme.azul, width: 1.5),
          ),
        ),
    ],
  );
}

Paint _linea(Color c, [double w = 3]) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

Paint _relleno(Color c) => Paint()..color = c;

const _madera = Color(0xFFD9A86C);
const _masa = Color(0xFFF3DDB3);

/// La tabla con algo que se va cortando en rodajas.
class _Tabla extends CustomPainter {
  _Tabla(this.cortes, this.total, this.salto, this.azul);

  final int cortes;
  final int total;
  final double salto;
  final Color azul;

  @override
  void paint(Canvas canvas, Size s) {
    final tabla = RRect.fromRectAndRadius(
      Rect.fromLTWH(10, s.height * 0.3, s.width - 20, s.height * 0.5),
      const Radius.circular(18),
    );
    canvas.drawRRect(tabla, _relleno(_madera));
    canvas.drawRRect(tabla, _linea(azul));
    // La verdura: una barra verde que se parte en rodajas.
    final y = s.height * 0.5;
    final ancho = s.width * 0.6;
    final x0 = (s.width - ancho) / 2;
    final paso = ancho / total;
    for (var i = 0; i < total; i++) {
      final separada = i < cortes ? 6.0 * (i + 1) - 3 * cortes : 0.0;
      final r = Rect.fromLTWH(x0 + i * paso + separada, y - 18, paso - 2, 36);
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(8)),
        _relleno(const Color(0xFF8CC46B)),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(8)),
        _linea(azul, 2),
      );
    }
    // El cuchillo, que baja al tocar.
    final cx = x0 + math.min(cortes, total - 1) * paso + paso;
    final top = s.height * 0.08 + salto * 30;
    final hoja = Path()
      ..moveTo(cx, top)
      ..lineTo(cx + 14, top + 10)
      ..lineTo(cx + 14, top + 56)
      ..lineTo(cx, top + 56)
      ..close();
    canvas.drawPath(hoja, _relleno(Colors.white));
    canvas.drawPath(hoja, _linea(azul));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(cx + 2, top - 34, 10, 34),
        const Radius.circular(4),
      ),
      _relleno(azul),
    );
  }

  @override
  bool shouldRepaint(_Tabla o) =>
      o.cortes != cortes || o.salto != salto || o.azul != azul;
}

/// La masa: crece con cada toque y se aplasta un poquito al tocarla.
class _Masa extends CustomPainter {
  _Masa(this.avance, this.salto, this.azul);

  final double avance;
  final double salto;
  final Color azul;

  @override
  void paint(Canvas canvas, Size s) {
    final tabla = RRect.fromRectAndRadius(
      Rect.fromLTWH(10, s.height * 0.55, s.width - 20, s.height * 0.35),
      const Radius.circular(18),
    );
    canvas.drawRRect(tabla, _relleno(_madera));
    canvas.drawRRect(tabla, _linea(azul));
    final ancho = s.width * (0.42 + 0.18 * avance) * (1 + 0.12 * salto);
    final alto = s.height * (0.26 + 0.14 * avance) * (1 - 0.2 * salto);
    final base = s.height * 0.72;
    final r = Rect.fromLTWH((s.width - ancho) / 2, base - alto, ancho, alto);
    final masa = RRect.fromRectAndCorners(
      r,
      topLeft: Radius.elliptical(ancho / 2, alto),
      topRight: Radius.elliptical(ancho / 2, alto),
      bottomLeft: const Radius.circular(14),
      bottomRight: const Radius.circular(14),
    );
    canvas.drawRRect(masa, _relleno(_masa));
    canvas.drawRRect(masa, _linea(azul));
    // Harina.
    final harina = _relleno(Colors.white);
    for (final (dx, dy) in [(-0.3, 0.9), (0.25, 0.85), (0.4, 0.95)]) {
      canvas.drawCircle(
        Offset(s.width / 2 + dx * s.width, base + dy * 10),
        3,
        harina,
      );
    }
    // Una carita contenta cuando ya está.
    if (avance >= 1) {
      final c = r.center;
      canvas.drawCircle(c.translate(-14, -4), 3, _relleno(azul));
      canvas.drawCircle(c.translate(14, -4), 3, _relleno(azul));
      canvas.drawArc(
        Rect.fromCenter(center: c.translate(0, 4), width: 16, height: 12),
        0.2,
        math.pi - 0.4,
        false,
        _linea(azul, 2.5),
      );
    }
  }

  @override
  bool shouldRepaint(_Masa o) =>
      o.avance != avance || o.salto != salto || o.azul != azul;
}

/// La licuadora: se llena de color mientras se mantiene apretado.
class _Licuadora extends CustomPainter {
  _Licuadora(this.avance, this.azul, this.amarillo);

  final double avance;
  final Color azul;
  final Color amarillo;

  @override
  void paint(Canvas canvas, Size s) {
    final vaso = Path()
      ..moveTo(s.width * 0.28, s.height * 0.08)
      ..lineTo(s.width * 0.72, s.height * 0.08)
      ..lineTo(s.width * 0.64, s.height * 0.7)
      ..lineTo(s.width * 0.36, s.height * 0.7)
      ..close();
    canvas.drawPath(vaso, _relleno(Colors.white));
    // Lo licuado sube desde abajo.
    canvas.save();
    canvas.clipPath(vaso);
    final alto = s.height * 0.62 * (0.25 + 0.75 * avance);
    final mezcla = Color.lerp(
      const Color(0xFFF3B0A0),
      const Color(0xFFEF8A7A),
      avance,
    )!;
    canvas.drawRect(
      Rect.fromLTWH(0, s.height * 0.7 - alto, s.width, alto),
      _relleno(mezcla),
    );
    // Trocitos que desaparecen al licuar.
    final trozos = _relleno(const Color(0xFFD9534F));
    for (var i = 0; i < 6; i++) {
      if (i / 6 < avance) continue;
      canvas.drawCircle(
        Offset(s.width * (0.4 + 0.04 * i), s.height * (0.62 - 0.03 * (i % 3))),
        6,
        trozos,
      );
    }
    canvas.restore();
    canvas.drawPath(vaso, _linea(azul));
    // Base.
    final base = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        s.width * 0.3,
        s.height * 0.7,
        s.width * 0.4,
        s.height * 0.2,
      ),
      const Radius.circular(10),
    );
    canvas.drawRRect(base, _relleno(azul));
    canvas.drawCircle(
      Offset(s.width / 2, s.height * 0.8),
      9,
      _relleno(amarillo),
    );
    // Tapa.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s.width * 0.26, s.height * 0.03, s.width * 0.48, 12),
        const Radius.circular(6),
      ),
      _relleno(azul),
    );
  }

  @override
  bool shouldRepaint(_Licuadora o) => o.avance != avance || o.azul != azul;
}

/// La sartén con el panqueque y la barra con la flecha que va y viene.
class _Sarten extends CustomPainter {
  _Sarten(this.flecha, this.giro, this.azul, this.amarillo);

  final double flecha;
  final double giro;
  final Color azul;
  final Color amarillo;

  @override
  void paint(Canvas canvas, Size s) {
    // Barra.
    final barra = Rect.fromLTWH(10, 10, s.width - 20, 22);
    canvas.drawRRect(
      RRect.fromRectAndRadius(barra, const Radius.circular(11)),
      _relleno(Colors.white),
    );
    canvas.drawRect(
      Rect.fromLTRB(
        barra.left + barra.width * _PasoCocinaScreenState.zona.$1,
        barra.top,
        barra.left + barra.width * _PasoCocinaScreenState.zona.$2,
        barra.bottom,
      ),
      _relleno(amarillo),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(barra, const Radius.circular(11)),
      _linea(azul, 2),
    );
    final fx = barra.left + barra.width * flecha;
    final punta = Path()
      ..moveTo(fx, barra.bottom + 2)
      ..lineTo(fx - 9, barra.bottom + 16)
      ..lineTo(fx + 9, barra.bottom + 16)
      ..close();
    canvas.drawPath(punta, _relleno(azul));
    // Sartén.
    final c = Offset(s.width / 2, s.height * 0.66);
    canvas.drawLine(
      c.translate(s.width * 0.3, 0),
      c.translate(s.width * 0.48, 0),
      _linea(azul, 10),
    );
    canvas.drawOval(
      Rect.fromCenter(center: c, width: s.width * 0.66, height: s.height * 0.3),
      _relleno(const Color(0xFF4A4F63)),
    );
    // Panqueque: sube y gira al acertar.
    final alto = math.sin(giro * math.pi) * 60;
    final aplastado = (math.cos(giro * 2 * math.pi)).abs().clamp(0.15, 1.0);
    final p = Rect.fromCenter(
      center: c.translate(0, -alto - 4),
      width: s.width * 0.44,
      height: s.height * 0.16 * aplastado,
    );
    canvas.drawOval(p, _relleno(const Color(0xFFF0C27A)));
    canvas.drawOval(p, _linea(azul, 2.5));
  }

  @override
  bool shouldRepaint(_Sarten o) =>
      o.flecha != flecha || o.giro != giro || o.azul != azul;
}

/// La olla vista desde arriba, con la cuchara donde está el dedo.
class _OllaRevolver extends CustomPainter {
  _OllaRevolver(this.cuchara, this.girado, this.azul);

  final double cuchara;
  final double girado;
  final Color azul;

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = s.width * 0.44;
    canvas.drawCircle(c, r, _relleno(const Color(0xFF4A4F63)));
    canvas.drawCircle(c, r * 0.86, _relleno(const Color(0xFFF2A65A)));
    // Remolino que gira con la cuchara.
    final remolino = _linea(const Color(0xFFFFD9A8), 4);
    for (var i = 0; i < 3; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r * (0.25 + 0.18 * i)),
        girado + i * 1.3,
        math.pi * 0.9,
        false,
        remolino,
      );
    }
    canvas.drawCircle(c, r, _linea(azul, 4));
    // Cuchara.
    final punta = c + Offset(math.cos(cuchara), math.sin(cuchara)) * r * 0.6;
    canvas.drawLine(c, punta, _linea(_madera, 10));
    canvas.drawCircle(punta, 12, _relleno(_madera));
    canvas.drawCircle(punta, 12, _linea(azul, 2));
  }

  @override
  bool shouldRepaint(_OllaRevolver o) =>
      o.cuchara != cuchara || o.girado != girado || o.azul != azul;
}

/// Un dumpling / rollito: abierto con el relleno, o cerrado.
class _Rollito extends CustomPainter {
  _Rollito(this.cerrado, this.azul);

  final bool cerrado;
  final Color azul;

  @override
  void paint(Canvas canvas, Size s) {
    final c = Offset(s.width / 2, s.height * 0.6);
    final ancho = s.width * 0.8;
    if (!cerrado) {
      final masa = Rect.fromCenter(
        center: c,
        width: ancho,
        height: s.height * 0.6,
      );
      canvas.drawOval(masa, _relleno(_masa));
      canvas.drawOval(masa, _linea(azul, 2.5));
      canvas.drawCircle(c, s.height * 0.14, _relleno(const Color(0xFF8CC46B)));
      return;
    }
    final cuerpo = Path()
      ..moveTo(c.dx - ancho / 2, c.dy + 12)
      ..quadraticBezierTo(
        c.dx,
        c.dy - s.height * 0.7,
        c.dx + ancho / 2,
        c.dy + 12,
      )
      ..close();
    canvas.drawPath(cuerpo, _relleno(_masa));
    canvas.drawPath(cuerpo, _linea(azul, 2.5));
    // Los pliegues.
    for (var i = -2; i <= 2; i++) {
      final x = c.dx + i * ancho * 0.12;
      canvas.drawLine(
        Offset(x, c.dy - s.height * 0.22 + (i.abs() * 4)),
        Offset(x, c.dy - s.height * 0.1 + (i.abs() * 4)),
        _linea(azul, 2),
      );
    }
  }

  @override
  bool shouldRepaint(_Rollito o) => o.cerrado != cerrado || o.azul != azul;
}
