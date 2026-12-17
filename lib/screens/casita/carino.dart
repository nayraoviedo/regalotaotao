import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../models/casita.dart';
import '../../theme.dart';
import '../../widgets/doodle.dart';

/// Corazoncitos que suben encima del cuarto mientras les hacen cariño a
/// los gatitos, con su "prrr".
class Corazoncitos extends StatefulWidget {
  const Corazoncitos({
    super.key,
    this.texto = 'prrr… prrr…',
    this.icono = Icons.favorite,
    this.color = const Color(0xFFE5675F),
  });

  /// Lo que se lee encima (también sirve para el juego y la comida).
  final String texto;

  /// Lo que sube: corazones, burbujas, notitas musicales, estrellitas.
  final IconData icono;
  final Color color;

  static const dura = Duration(milliseconds: 2600);

  @override
  State<Corazoncitos> createState() => _CorazoncitosState();
}

class _CorazoncitosState extends State<Corazoncitos>
    with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(
    vsync: this,
    duration: Corazoncitos.dura,
  )..forward();

  // Dónde sale cada corazón (x de 0 a 1), cuándo y de qué tamaño.
  static const _corazones = [
    (0.30, 0.00, 22.0),
    (0.55, 0.10, 18.0),
    (0.42, 0.22, 26.0),
    (0.66, 0.30, 20.0),
    (0.36, 0.42, 18.0),
    (0.60, 0.50, 24.0),
    (0.48, 0.60, 20.0),
  ];

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _anim,
      builder: (context, _) => LayoutBuilder(
        builder: (context, c) {
          final t = _anim.value;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              for (final (x, empieza, tam) in _corazones)
                if (t > empieza)
                  _corazon(c, x, (t - empieza) / (1 - empieza), tam),
              Positioned(
                left: 0,
                right: 0,
                top: c.maxHeight * 0.18,
                child: Opacity(
                  opacity: t < 0.85 ? 1 : (1 - t) / 0.15,
                  child: Text(
                    widget.texto,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppTheme.manuscrita,
                      fontSize: 26,
                      color: AppTheme.azul,
                      shadows: const [
                        Shadow(color: Colors.white, blurRadius: 6),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );

  Widget _corazon(BoxConstraints c, double x, double avance, double tam) {
    final y = c.maxHeight * (0.72 - 0.55 * avance);
    final vaiven = math.sin(avance * math.pi * 3) * 10;
    return Positioned(
      left: c.maxWidth * x + vaiven - tam / 2,
      top: y,
      child: Opacity(
        opacity: (1 - avance).clamp(0, 1),
        child: Doodle(widget.icono, size: tam, color: widget.color),
      ),
    );
  }
}

/// Qué hacen los gatitos cuando les hacen cariño (cambia cada vez).
const frasesCarino = [
  '¡Los gatitos ronronean felices!',
  '¡Los gatitos se estiran para que sigas!',
  '¡Los gatitos cierran los ojitos de gusto!',
  '¡Los gatitos te dan cabezazos de cariño!',
  '¡Los gatitos amasan con sus patitas!',
];

/// La maceta: crece un poquito cada semana que la riegan los dos.
class MacetaCard extends StatelessWidget {
  const MacetaCard({
    super.key,
    required this.maceta,
    required this.hoy,
    required this.yo,
    required this.ocupado,
    required this.onRegar,
    this.pareja,
    this.parejaUid,
  });

  final Maceta maceta;
  final DateTime hoy;
  final String yo;
  final String? pareja;
  final String? parejaUid;
  final bool ocupado;
  final VoidCallback? onRegar;

  @override
  Widget build(BuildContext context) {
    final regaron = maceta.regaronEn(hoy);
    final yoSi = regaron.contains(yo);
    final ellaSi = parejaUid != null && regaron.contains(parejaUid);
    final quienes = [
      yoSi ? 'tú ya la regaste' : 'tú todavía no',
      if (pareja != null) ellaSi ? '$pareja ya la regó' : '$pareja todavía no',
    ].join(' · ');
    final siguiente = maceta.etapa < Maceta.conFlor
        ? Maceta.nombres[maceta.etapa + 1].toLowerCase()
        : 'otra flor';
    final texto = pareja == null
        ? 'Riégala una vez por semana y crece.'
        : yoSi && ellaSi
        ? '¡La regaron los dos esta semana y creció! La próxima semana, más.'
        : 'Si la riegan los dos esta semana, le sale $siguiente.';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          CustomPaint(
            size: const Size(64, 80),
            painter: MacetaPainter(maceta.etapa, AppTheme.azul),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Nuestra maceta: ${maceta.nombre.toLowerCase()}',
                  style: TextStyle(
                    color: AppTheme.azul,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  texto,
                  style: const TextStyle(color: AppTheme.gris, fontSize: 13),
                ),
                const SizedBox(height: 2),
                Text(
                  'Esta semana: $quienes',
                  key: const Key('maceta-quienes'),
                  style: const TextStyle(color: AppTheme.gris, fontSize: 12),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  key: const Key('maceta-regar'),
                  onPressed: ocupado || yoSi ? null : onRegar,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  child: Text(yoSi ? 'Ya la regaste' : 'Regar'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// La maceta dibujada según cuánto creció.
class MacetaPainter extends CustomPainter {
  MacetaPainter(this.etapa, this.azul);

  final int etapa;
  final Color azul;

  @override
  void paint(Canvas canvas, Size s) {
    final linea = Paint()
      ..color = azul
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    const verde = Color(0xFF7DB65A);
    final hoja = Paint()..color = verde;
    final tierraY = s.height * 0.62;
    final cx = s.width / 2;
    // El tallo y las hojas, según la etapa.
    final alto = switch (etapa) {
      0 => 0.0,
      1 => s.height * 0.12,
      2 => s.height * 0.24,
      3 => s.height * 0.36,
      _ => s.height * 0.44,
    };
    if (etapa == 0) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx, tierraY - 2), width: 8, height: 5),
        Paint()..color = const Color(0xFF8B5E3C),
      );
    } else {
      final tope = Offset(cx, tierraY - alto);
      canvas.drawLine(Offset(cx, tierraY), tope, linea..color = verde);
      linea.color = azul;
      void hojita(double t, int lado) {
        final p = Offset(cx, tierraY - alto * t);
        final r = Rect.fromCenter(
          center: p.translate(lado * 8.0, -2),
          width: 14,
          height: 8,
        );
        canvas.save();
        canvas.translate(r.center.dx, r.center.dy);
        canvas.rotate(lado * -0.5);
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 14, height: 8),
          hoja,
        );
        canvas.restore();
      }

      hojita(1, -1);
      if (etapa >= 2) hojita(0.5, 1);
      if (etapa >= 3) hojita(0.75, -1);
      if (etapa >= 3) hojita(0.3, -1);
      if (etapa >= Maceta.conFlor) {
        // Una flor arriba, y más flores chiquitas cada semana extra.
        final flores = (etapa - Maceta.conFlor + 1).clamp(1, 4);
        final lugares = [
          tope,
          tope.translate(-14, 12),
          tope.translate(14, 10),
          tope.translate(-12, 24),
        ];
        for (var i = 0; i < flores; i++) {
          final c = lugares[i];
          final r = i == 0 ? 6.0 : 4.5;
          for (var k = 0; k < 5; k++) {
            final a = k * 2 * math.pi / 5;
            canvas.drawCircle(
              c + Offset(math.cos(a), math.sin(a)) * r,
              r * 0.75,
              Paint()..color = AppTheme.amarillo,
            );
          }
          canvas.drawCircle(
            c,
            r * 0.6,
            Paint()..color = const Color(0xFFE5675F),
          );
        }
      }
    }
    // La maceta.
    final maceta = Path()
      ..moveTo(s.width * 0.14, tierraY - 4)
      ..lineTo(s.width * 0.86, tierraY - 4)
      ..lineTo(s.width * 0.74, s.height * 0.98)
      ..lineTo(s.width * 0.26, s.height * 0.98)
      ..close();
    canvas.drawPath(maceta, Paint()..color = const Color(0xFFD9805A));
    canvas.drawPath(maceta, linea);
    canvas.drawLine(
      Offset(s.width * 0.14, tierraY + 6),
      Offset(s.width * 0.86, tierraY + 6),
      linea,
    );
  }

  @override
  bool shouldRepaint(MacetaPainter o) => o.etapa != etapa || o.azul != azul;
}
