import 'package:material_ui/material_ui.dart';

import '../../models/app_user.dart';
import '../../models/couple.dart';
import '../../services/mas_juegos_service.dart';
import '../../theme.dart';
import 'festejo.dart';

/// Responde rápido, con Firebase.
class RapidoScreen extends StatefulWidget {
  const RapidoScreen({
    super.key,
    required this.me,
    required this.couple,
    this.partner,
  });

  final AppUser me;
  final Couple couple;
  final AppUser? partner;

  @override
  State<RapidoScreen> createState() => _RapidoScreenState();
}

class _RapidoScreenState extends State<RapidoScreen> {
  final _svc = MasJuegosService.instance;
  final _cobradas = <String>{};
  late final _stream = _svc.watchRapido(widget.couple.id);

  void _alVer(List<Rapido> partidas) {
    final uid = widget.me.uid;
    final p = partidas.firstOrNull;
    if (p == null || !p.puedeCobrar(uid) || !_cobradas.add(p.id)) return;
    _svc
        .cobrarRapido(widget.couple.id, uid, p.id)
        .then(
          (n) {
            if (!mounted) return;
            festejarJuntos(
              context,
              coupleId: widget.couple.id,
              uid: uid,
              titulo: p.puntos >= 3
                  ? '¡Piensan igualito!'
                  : '¡Coincidieron en ${p.puntos}!',
              ganado: n,
            );
          },
          onError: (_) {
            _cobradas.remove(p.id);
          },
        );
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Rapido>>(
    stream: _stream,
    builder: (context, snap) {
      if (snap.data case final l?) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _alVer(l));
      }
      return RapidoView(
        partidas: snap.data,
        yo: widget.me.uid,
        pareja: widget.partner?.name ?? 'Tu pareja',
        onNueva: (c) => _svc.nuevaRapido(widget.couple.id, widget.me.uid, c),
        onResponder: (p, r) =>
            _svc.responderRapido(widget.couple.id, widget.me.uid, p.id, r),
      );
    },
  );
}

/// Responde rápido sin Firebase (pruebas y capturas).
class RapidoView extends StatefulWidget {
  const RapidoView({
    super.key,
    required this.partidas,
    required this.yo,
    required this.pareja,
    required this.onNueva,
    required this.onResponder,
  });

  /// La primera es la más nueva. Null mientras carga.
  final List<Rapido>? partidas;
  final String yo;
  final String pareja;

  /// Crea una partida con esas categorías y devuelve su id.
  final Future<String> Function(List<int> categorias) onNueva;
  final Future<void> Function(Rapido partida, List<String> respuestas)
  onResponder;

  @override
  State<RapidoView> createState() => _RapidoViewState();
}

class _RapidoViewState extends State<RapidoView> {
  /// La partida que estoy respondiendo ahora (null: no estoy jugando).
  Rapido? _jugando;
  bool _ocupado = false;

  void _aviso(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t)));

  Future<void> _nueva() async {
    setState(() => _ocupado = true);
    try {
      final recientes = [
        for (final p in (widget.partidas ?? const <Rapido>[]).take(8))
          ...p.categorias,
      ];
      final cats = Rapido.elegir(null, recientes);
      final id = await widget.onNueva(cats);
      if (!mounted) return;
      setState(
        () => _jugando = Rapido(id: id, por: widget.yo, categorias: cats),
      );
    } catch (_) {
      _aviso('No se pudo empezar. Prueba otra vez.');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _terminar(List<String> respuestas) async {
    final p = _jugando;
    if (p == null) return;
    setState(() => _ocupado = true);
    try {
      await widget.onResponder(p, respuestas);
      if (!mounted) return;
      setState(() => _jugando = null);
    } catch (_) {
      _aviso('No se pudo guardar. Prueba otra vez.');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final partidas = widget.partidas;
    final Widget cuerpo;
    if (_jugando case final p?) {
      cuerpo = _Jugar(
        key: ValueKey(p.id),
        partida: p,
        ocupado: _ocupado,
        onListo: _terminar,
      );
    } else if (partidas == null) {
      cuerpo = const Center(child: CircularProgressIndicator());
    } else {
      cuerpo = ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: _inicio(partidas),
      );
    }
    return PopScope(
      canPop: _jugando == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _jugando = null);
      },
      child: Scaffold(
        backgroundColor: AppTheme.crema,
        appBar: AppBar(
          title: const Text(
            'Responde rápido',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        body: SafeArea(child: cuerpo),
      ),
    );
  }

  List<Widget> _inicio(List<Rapido> partidas) {
    final yo = widget.yo;
    final pareja = widget.pareja;
    final p = partidas.firstOrNull;
    final nueva = FilledButton(
      key: const Key('rapido-nueva'),
      onPressed: _ocupado ? null : _nueva,
      style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
      child: Text(p == null ? '¡Empezar!' : 'Otra partida'),
    );
    if (p == null) {
      return [
        const _Titulo('¿Piensan igual?'),
        const _Texto(
          'Salen 5 categorías, como "una fruta roja". Tienes 10 segundos '
          'para escribir lo primero que se te ocurra. Después juega tu '
          'pareja con las mismas. Ganan un punto cada vez que escriben lo '
          'mismo.',
        ),
        const SizedBox(height: 16),
        nueva,
      ];
    }
    if (!p.terminada && !p.respondio(yo)) {
      return [
        _Titulo(
          p.respuestas.isEmpty
              ? 'Partida nueva'
              : '¡$pareja ya respondió! Te toca',
        ),
        const _Texto(
          'Son 5 categorías y tienes 10 segundos para cada una. Escribe lo '
          'primero que se te ocurra: no pienses mucho.',
        ),
        const SizedBox(height: 16),
        FilledButton(
          key: const Key('rapido-empezar'),
          onPressed: () => setState(() => _jugando = p),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
          child: const Text('¡Estoy listo o lista!'),
        ),
      ];
    }
    if (!p.terminada) {
      return [
        _Titulo('Esperando a $pareja'),
        _Texto('Te avisamos cuando responda. Esto fue lo que escribiste:'),
        const SizedBox(height: 12),
        for (var i = 0; i < Rapido.rondas; i++)
          _Fila(
            categoria: p.categoria(i),
            mia: p.respuestas[yo]?.elementAtOrNull(i) ?? '',
          ),
      ];
    }
    final suyas = [
      for (final e in p.respuestas.entries)
        if (e.key != yo) ...e.value,
    ];
    final iguales = p.coincidencias();
    final puntos = p.puntos;
    final mejor = partidas
        .where((x) => x.terminada)
        .fold(0, (m, x) => x.puntos > m ? x.puntos : m);
    return [
      _Titulo(switch (puntos) {
        0 => 'Esta vez no coincidieron',
        5 => '¡Coincidieron en las 5!',
        _ => 'Coincidieron en $puntos de 5',
      }),
      _Texto(
        puntos >= 3
            ? '¡Piensan igualito! Su mejor partida: $mejor de 5.'
            : 'Su mejor partida: $mejor de 5. ¿Otra?',
      ),
      const SizedBox(height: 12),
      for (var i = 0; i < Rapido.rondas; i++)
        _Fila(
          categoria: p.categoria(i),
          mia: p.respuestas[yo]?.elementAtOrNull(i) ?? '',
          suya: suyas.elementAtOrNull(i) ?? '',
          pareja: pareja,
          igual: iguales[i],
        ),
      const SizedBox(height: 16),
      nueva,
    ];
  }
}

/// Las 5 categorías, una tras otra, con 10 segundos cada una.
class _Jugar extends StatefulWidget {
  const _Jugar({
    super.key,
    required this.partida,
    required this.ocupado,
    required this.onListo,
  });

  final Rapido partida;
  final bool ocupado;
  final Future<void> Function(List<String> respuestas) onListo;

  @override
  State<_Jugar> createState() => _JugarState();
}

class _JugarState extends State<_Jugar> with SingleTickerProviderStateMixin {
  final _texto = TextEditingController();
  final _foco = FocusNode();
  final _respuestas = <String>[];
  late final _reloj = AnimationController(
    vsync: this,
    duration: const Duration(seconds: Rapido.segundos),
  );

  @override
  void initState() {
    super.initState();
    _reloj.addStatusListener((s) {
      if (s == AnimationStatus.completed) _siguiente();
    });
    _reloj.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _foco.requestFocus();
    });
  }

  @override
  void dispose() {
    _reloj.dispose();
    _texto.dispose();
    _foco.dispose();
    super.dispose();
  }

  void _siguiente() {
    if (_respuestas.length >= Rapido.rondas) return;
    setState(() {
      _respuestas.add(_texto.text.trim());
      _texto.clear();
    });
    if (_respuestas.length >= Rapido.rondas) {
      _reloj.stop();
      widget.onListo(List.of(_respuestas));
    } else {
      _reloj.forward(from: 0);
      _foco.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final i = _respuestas.length;
    if (i >= Rapido.rondas) {
      return const Center(child: CircularProgressIndicator());
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${i + 1} de ${Rapido.rondas}',
            style: const TextStyle(
              color: AppTheme.gris,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          AnimatedBuilder(
            animation: _reloj,
            builder: (context, _) {
              final quedan = (Rapido.segundos * (1 - _reloj.value)).ceil();
              return Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: 1 - _reloj.value,
                        minHeight: 12,
                        color: quedan <= 3 ? AppTheme.amarillo : AppTheme.azul,
                        backgroundColor: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 34,
                    child: Text(
                      '$quedan',
                      key: const Key('rapido-segundos'),
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: AppTheme.azul,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 28),
          Text(
            widget.partida.categoria(i),
            key: const Key('rapido-categoria'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.azul,
              fontSize: 28,
              height: 1.2,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 24),
          TextField(
            key: const Key('rapido-campo'),
            controller: _texto,
            focusNode: _foco,
            maxLength: Rapido.maxRespuesta,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            onSubmitted: (_) => _siguiente(),
            style: const TextStyle(fontSize: 20),
            decoration: const InputDecoration(
              hintText: 'Lo primero que se te ocurra',
              filled: true,
              fillColor: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('rapido-siguiente'),
            onPressed: widget.ocupado ? null : _siguiente,
            style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
            child: Text(i == Rapido.rondas - 1 ? 'Terminar' : 'Siguiente'),
          ),
        ],
      ),
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 4),
    child: Text(
      texto,
      key: const Key('rapido-titulo'),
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

/// Una categoría con lo que escribió cada uno.
class _Fila extends StatelessWidget {
  const _Fila({
    required this.categoria,
    required this.mia,
    this.suya,
    this.pareja,
    this.igual = false,
  });

  final String categoria;
  final String mia;
  final String? suya;
  final String? pareja;
  final bool igual;

  @override
  Widget build(BuildContext context) {
    String o(String s) => s.isEmpty ? '(no alcanzó)' : s;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: igual ? AppTheme.amarillo.withValues(alpha: 0.45) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: igual ? AppTheme.amarillo : const Color(0xFFE6DFD3),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  categoria.toUpperCase(),
                  style: const TextStyle(
                    color: AppTheme.gris,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              if (igual)
                Text(
                  '¡IGUALES!',
                  style: TextStyle(
                    color: AppTheme.azul,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            suya == null ? o(mia) : 'Tú: ${o(mia)}',
            style: TextStyle(
              color: AppTheme.azul,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (suya case final s?)
            Text(
              '$pareja: ${o(s)}',
              style: TextStyle(
                color: AppTheme.azul,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
    );
  }
}
