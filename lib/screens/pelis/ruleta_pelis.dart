import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../models/peli.dart';
import '../../services/pelis_service.dart';
import '../../theme.dart';
import 'dibujo_peli.dart';

/// Cuántas caben en la ruleta (si hay más, se eligen al azar).
const maxEnRuleta = 12;

/// Lo que puede salir en la ruleta: lo que están viendo y lo que tienen por
/// ver. Si [elegidas] no es null, solo entran esas (las que ya no existen o
/// ya se vieron se descartan solas). Caben [maxEnRuleta]: siempre las mismas
/// (las más nuevas), así la rueda no cambia sola al redibujarse.
List<Peli> opcionesRuleta(
  List<Peli> pelis, {
  Set<String>? elegidas,
  math.Random? azar,
}) {
  final o = pelis
      .where(
        (p) =>
            p.estado != EstadoPeli.vista &&
            (elegidas == null || elegidas.contains(p.id)),
      )
      .toList();
  return o.length <= maxEnRuleta ? o : o.take(maxEnRuleta).toList();
}

/// Hoja para escoger cuáles de "Viendo" y "Por ver" entran en la ruleta.
Future<Set<String>?> _elegirCuales(
  BuildContext context,
  List<Peli> candidatas,
  Set<String> actuales,
) {
  final sel = {...actuales};
  return showModalBottomSheet<Set<String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.crema,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) {
        final viendo = [
          for (final p in candidatas)
            if (p.estado == EstadoPeli.viendo) p,
        ];
        final porVer = [
          for (final p in candidatas)
            if (p.estado == EstadoPeli.porVer) p,
        ];
        List<Widget> grupo(String titulo, List<Peli> lista) => [
          if (lista.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 4),
              child: Text(
                titulo,
                style: TextStyle(
                  color: AppTheme.azul,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            for (final p in lista)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: sel.contains(p.id),
                onChanged: sel.contains(p.id) || sel.length < maxEnRuleta
                    ? (v) => setLocal(() {
                        if (v == true) {
                          sel.add(p.id);
                        } else {
                          sel.remove(p.id);
                        }
                      })
                    : null,
                title: Text(p.titulo),
              ),
          ],
        ];
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '¿Cuáles entran en la ruleta?',
                  style: TextStyle(
                    color: AppTheme.azul,
                    fontWeight: FontWeight.w700,
                    fontSize: 20,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  sel.length < 2
                      ? 'Elige al menos 2 (máximo $maxEnRuleta).'
                      : 'Elegidas: ${sel.length} de $maxEnRuleta como máximo.',
                  style: const TextStyle(color: AppTheme.gris),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      ...grupo('Viendo', viendo),
                      ...grupo('Por ver', porVer),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: sel.length >= 2
                      ? () => Navigator.of(ctx).pop(sel)
                      : null,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('Listo'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Hoja con la ruleta compartida: quien la gira la guarda en Firestore y en
/// el celular de su pareja gira igual y cae en la misma.
Future<void> showRuleta(
  BuildContext context, {
  required String coupleId,
  required String uid,
  required String partnerName,
  required List<Peli> pelis,
  required ValueChanged<Peli> onVer,
  Stream<List<Peli>>? cambios,
}) {
  final giros = PelisService.instance.watchRuleta(coupleId);
  // null = las de siempre (todo lo de "Viendo" y "Por ver", hasta 12).
  Set<String>? elegidas;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.crema,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheet) => StatefulBuilder(
      builder: (sheet, setSheet) => StreamBuilder<List<Peli>>(
        stream: cambios,
        initialData: pelis,
        builder: (sheet, lista) {
          final actuales = lista.data ?? pelis;
          final candidatas = [
            for (final p in actuales)
              if (p.estado != EstadoPeli.vista) p,
          ];
          final opciones = opcionesRuleta(actuales, elegidas: elegidas);
          return StreamBuilder<GiroRuleta?>(
            stream: giros,
            builder: (sheet, snap) => RuletaPelis(
              opciones: opciones,
              vigentes: {for (final p in candidatas) p.id},
              onElegir: candidatas.length < 2
                  ? null
                  : () async {
                      final nuevas = await _elegirCuales(sheet, candidatas, {
                        for (final p in opciones) p.id,
                      });
                      if (nuevas != null && sheet.mounted) {
                        setSheet(() => elegidas = nuevas);
                      }
                    },
              textoElegir:
                  'Elegir cuáles (${opciones.length} de ${candidatas.length})',
              giro: snap.data,
              cargando: snap.connectionState == ConnectionState.waiting,
              miUid: uid,
              partnerName: partnerName,
              onGirar: (g) async {
                try {
                  await PelisService.instance.girar(coupleId, g);
                } catch (_) {
                  if (sheet.mounted) {
                    ScaffoldMessenger.of(sheet).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'No se pudo compartir el giro con tu pareja',
                        ),
                      ),
                    );
                  }
                }
              },
              onVer: (id) {
                final p = actuales.where((p) => p.id == id).firstOrNull;
                if (p == null) {
                  ScaffoldMessenger.of(sheet).showSnackBar(
                    const SnackBar(content: Text('Esa ya no está en su lista')),
                  );
                  return;
                }
                Navigator.of(sheet).pop();
                onVer(p);
              },
            ),
          );
        },
      ),
    ),
  );
}

/// La ruleta (sin Firebase). Muestra el último [giro] de los dos: si es
/// nuevo (lo acaba de girar tu pareja), gira hasta caer en el mismo.
class RuletaPelis extends StatefulWidget {
  const RuletaPelis({
    super.key,
    required this.opciones,
    required this.onVer,
    required this.onGirar,
    this.vigentes,
    this.onElegir,
    this.textoElegir = 'Elegir cuáles',
    this.giro,
    this.miUid = '',
    this.partnerName = 'Tu pareja',
    this.cargando = false,
    this.azar,
    this.ahora,
    this.duracion = const Duration(milliseconds: 3200),
  });

  /// Lo que puede salir si giras tú.
  final List<Peli> opciones;

  /// Ids de todo lo que existe ahora y puede salir en la ruleta
  /// (null = no revisar). Un giro guardado con algo que ya no está aquí
  /// (porque lo borraron o ya lo vieron) se ignora al abrir la ruleta.
  final Set<String>? vigentes;

  /// Abre la hoja para elegir cuáles entran en la ruleta (null = no se
  /// ofrece).
  final VoidCallback? onElegir;
  final String textoElegir;

  /// El último giro guardado (de cualquiera de los dos).
  final GiroRuleta? giro;
  final String miUid;
  final String partnerName;
  final bool cargando;
  final ValueChanged<String> onVer;
  final Future<void> Function(GiroRuleta) onGirar;
  final math.Random? azar;
  final DateTime Function()? ahora;
  final Duration duracion;

  /// Un giro de hace menos de esto se anima al abrir la ruleta.
  static const reciente = Duration(minutes: 2);

  @override
  State<RuletaPelis> createState() => _RuletaPelisState();
}

class _RuletaPelisState extends State<RuletaPelis>
    with SingleTickerProviderStateMixin {
  late final _azar = widget.azar ?? math.Random();
  late final _ctrl = AnimationController(
    vsync: this,
    duration: widget.duracion,
  );
  late double _desde;
  late double _hasta;

  /// Lo que se ve en la rueda ahora.
  late List<OpcionRuleta> _rueda;

  /// El giro que ya se mostró (por su token).
  String? _visto;

  /// El que está en pantalla, con su resultado (null mientras gira).
  GiroRuleta? _mostrado;
  bool _resultado = false;

  double get _angulo =>
      _desde + (_hasta - _desde) * Curves.easeOutCubic.transform(_ctrl.value);

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(() => setState(() {}));
    _rueda = [for (final p in widget.opciones) OpcionRuleta.de(p)];
    // Al abrir, la flechita apunta al centro de la primera.
    _desde = _hasta = -math.pi / math.max(_rueda.length, 1);
    final g = widget.giro;
    if (g != null) _recibir(g, alAbrir: true);
  }

  @override
  void didUpdateWidget(RuletaPelis old) {
    super.didUpdateWidget(old);
    final g = widget.giro;
    if (g != null && g.token != _visto) {
      _recibir(g, alAbrir: false);
    }
    final mostrado = _mostrado;
    if (mostrado != null && !_sigueVigente(mostrado)) {
      _ctrl.stop();
      _mostrado = null;
      _resultado = false;
    }
    if (_mostrado == null && !_ctrl.isAnimating) {
      _rueda = [for (final p in widget.opciones) OpcionRuleta.de(p)];
      _desde = _hasta = -math.pi / math.max(_rueda.length, 1);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  /// Ángulo final para que la flechita caiga en la elegida.
  static double _objetivo(GiroRuleta g) {
    final seg = 2 * math.pi / g.opciones.length;
    return -((g.elegida + 0.5 + g.jitter) * seg);
  }

  /// El giro guardado sirve solo si todo lo que tenía la rueda sigue
  /// existiendo (si no, mostraría algo que ya borraron).
  bool _sigueVigente(GiroRuleta g) {
    final v = widget.vigentes;
    return v == null || g.opciones.every((o) => v.contains(o.id));
  }

  void _recibir(GiroRuleta g, {required bool alAbrir}) {
    _visto = g.token;
    // Un giro con algo ya borrado o ya visto se ignora, al abrir y en vivo:
    // la rueda queda con lo que hay ahora y se puede volver a girar.
    if (!_sigueVigente(g)) return;
    final ahora = (widget.ahora ?? DateTime.now)();
    final reciente =
        g.cuando == null ||
        ahora.difference(g.cuando!).abs() < RuletaPelis.reciente;
    if (alAbrir && !reciente) {
      // Uno viejo: se muestra quieto, ya en su resultado.
      _rueda = g.opciones;
      _desde = _hasta = _objetivo(g);
      _mostrado = g;
      _resultado = true;
      return;
    }
    _animar(g);
  }

  void _animar(GiroRuleta g) {
    final actual = _angulo;
    var delta = (_objetivo(g) - actual) % (2 * math.pi);
    if (delta < 0) delta += 2 * math.pi;
    // Se llama desde initState, didUpdateWidget o dentro de un setState:
    // en los tres casos la ruleta se vuelve a dibujar sola.
    _rueda = g.opciones;
    _mostrado = g;
    _resultado = false;
    _desde = actual;
    _hasta = actual + 5 * 2 * math.pi + delta;
    _ctrl.forward(from: 0).whenComplete(() {
      if (!mounted || !identical(_mostrado, g)) return;
      if (_sigueVigente(g)) {
        setState(() => _resultado = true);
        return;
      }
      setState(() {
        _mostrado = null;
        _resultado = false;
        _rueda = [for (final p in widget.opciones) OpcionRuleta.de(p)];
        _desde = _hasta = -math.pi / math.max(_rueda.length, 1);
      });
    });
  }

  void _girar() {
    final o = widget.opciones;
    final g = GiroRuleta(
      por: widget.miUid,
      opciones: [for (final p in o) OpcionRuleta.de(p)],
      elegida: _azar.nextInt(o.length),
      jitter: (_azar.nextDouble() - 0.5) * 0.6,
      token:
          '${DateTime.now().microsecondsSinceEpoch}${_azar.nextInt(1 << 30)}',
    );
    _visto = g.token;
    setState(() => _animar(g));
    widget.onGirar(g);
  }

  @override
  Widget build(BuildContext context) {
    final azul = AppTheme.azul;
    final puedeGirar = widget.opciones.length >= 2;
    final girando = _ctrl.isAnimating;
    final g = _mostrado;
    final deTuPareja = g != null && g.por != widget.miUid;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Palomitas(size: 32),
              const SizedBox(width: 10),
              Text(
                '¿Qué vemos hoy?',
                style: TextStyle(
                  color: azul,
                  fontWeight: FontWeight.w700,
                  fontSize: 20,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            g == null && !puedeGirar
                ? 'Agrega al menos dos en "Viendo" o "Por ver" y la ruleta '
                      'elige por ustedes.'
                : deTuPareja && girando
                ? '¡${widget.partnerName} está girando la ruleta!'
                : 'Cuando uno la gira, en el celular del otro gira igual y '
                      'cae en lo mismo.',
            style: const TextStyle(color: AppTheme.gris, height: 1.35),
          ),
          if (widget.onElegir != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: girando ? null : widget.onElegir,
                child: Text(widget.textoElegir),
              ),
            ),
          if (_rueda.length >= 2) ...[
            const SizedBox(height: 16),
            Center(
              child: SizedBox(
                width: 290,
                height: 300,
                child: Stack(
                  alignment: Alignment.topCenter,
                  children: [
                    Positioned(
                      top: 10,
                      child: Transform.rotate(
                        angle: _angulo,
                        child: CustomPaint(
                          size: const Size.square(280),
                          painter: _Rueda(
                            [for (final o in _rueda) o.titulo],
                            azul: azul,
                            colores: [
                              AppTheme.amarillo,
                              const Color(0xFFF2A7B5),
                              const Color(0xFF9CC3E6),
                              const Color(0xFF9ED3A8),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // La flechita que marca la elegida.
                    CustomPaint(
                      size: const Size(28, 26),
                      painter: _Flecha(azul),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (g != null && _resultado) ...[
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: deTuPareja
                        ? '${widget.partnerName} giró y toca: '
                        : 'Hoy toca: ',
                  ),
                  TextSpan(
                    text: g.resultado.titulo,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              textAlign: TextAlign.center,
              style: TextStyle(color: azul, fontSize: 18),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: puedeGirar ? _girar : null,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                      shape: const StadiumBorder(),
                    ),
                    child: const Text('Otra vez'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => widget.onVer(g.resultado.id),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                      shape: const StadiumBorder(),
                    ),
                    child: const Text('¡A verla!'),
                  ),
                ),
              ],
            ),
          ] else if (puedeGirar || girando)
            FilledButton(
              onPressed: girando || widget.cargando ? null : _girar,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: const StadiumBorder(),
              ),
              child: Text(girando ? 'Girando…' : 'Girar la ruleta'),
            ),
        ],
      ),
    );
  }
}

class _Rueda extends CustomPainter {
  _Rueda(this.titulos, {required this.azul, required this.colores});

  final List<String> titulos;
  final Color azul;
  final List<Color> colores;

  @override
  void paint(Canvas canvas, Size size) {
    final n = titulos.length;
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final seg = 2 * math.pi / n;
    final rect = Rect.fromCircle(center: c, radius: r);
    final borde = Paint()
      ..color = azul
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    for (var i = 0; i < n; i++) {
      // Empieza arriba (-90°) y va en el sentido del reloj.
      final ini = -math.pi / 2 + i * seg;
      // Con un número impar, que la última no repita color con la primera.
      final color =
          colores[(i == n - 1 && n % colores.length == 1)
              ? 1
              : i % colores.length];
      canvas.drawArc(rect, ini, seg, true, Paint()..color = color);
      canvas.drawArc(rect, ini, seg, true, borde);

      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(ini + seg / 2);
      final tp = TextPainter(
        text: TextSpan(
          text: titulos[i],
          style: TextStyle(
            color: azul,
            fontSize: n > 8 ? 11 : 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        maxLines: 1,
        ellipsis: '…',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: r * 0.66);
      tp.paint(canvas, Offset(r * 0.26, -tp.height / 2));
      canvas.restore();
    }
    canvas.drawCircle(c, r * 0.12, Paint()..color = AppTheme.crema);
    canvas.drawCircle(c, r * 0.12, borde);
  }

  @override
  bool shouldRepaint(_Rueda old) => old.titulos != titulos || old.azul != azul;
}

class _Flecha extends CustomPainter {
  _Flecha(this.azul);
  final Color azul;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = AppTheme.crema);
    canvas.drawPath(
      path,
      Paint()
        ..color = azul
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_Flecha old) => old.azul != azul;
}
