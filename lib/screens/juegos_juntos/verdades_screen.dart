import 'package:material_ui/material_ui.dart';

import '../../models/app_user.dart';
import '../../models/couple.dart';
import '../../services/palabra_service.dart';
import '../../theme.dart';
import 'festejo.dart';

/// Dos verdades y una mentira, con Firebase.
class VerdadesScreen extends StatefulWidget {
  const VerdadesScreen({
    super.key,
    required this.me,
    required this.couple,
    this.partner,
  });

  final AppUser me;
  final Couple couple;
  final AppUser? partner;

  @override
  State<VerdadesScreen> createState() => _VerdadesScreenState();
}

class _VerdadesScreenState extends State<VerdadesScreen> {
  final _svc = PalabraService.instance;
  final _cobradas = <String>{};
  late final _stream = _svc.watchVerdades(widget.couple.id);

  void _alVer(List<Verdades> partidas) {
    final uid = widget.me.uid;
    final p = partidas.firstOrNull;
    if (p == null || !p.puedeCobrar(uid) || !_cobradas.add(p.id)) return;
    _svc
        .cobrarVerdades(widget.couple.id, uid, p.id)
        .then(
          (n) {
            if (!mounted) return;
            festejarJuntos(
              context,
              coupleId: widget.couple.id,
              uid: uid,
              titulo: p.descubierta
                  ? '¡Descubrieron la mentira!'
                  : '¡Qué buena mentira!',
              ganado: n,
            );
          },
          onError: (_) {
            _cobradas.remove(p.id);
          },
        );
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Verdades>>(
    stream: _stream,
    builder: (context, snap) {
      if (snap.data case final l?) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _alVer(l));
      }
      return VerdadesView(
        partidas: snap.data,
        yo: widget.me.uid,
        pareja: widget.partner?.name ?? 'Tu pareja',
        onEscribir: (frases, mentira) => _svc.escribirVerdades(
          widget.couple.id,
          widget.me.uid,
          frases,
          mentira,
        ),
        onAdivinar: (p, cual) =>
            _svc.adivinarMentira(widget.couple.id, p.id, cual),
      );
    },
  );
}

/// Dos verdades y una mentira sin Firebase (pruebas y capturas).
class VerdadesView extends StatefulWidget {
  const VerdadesView({
    super.key,
    required this.partidas,
    required this.yo,
    required this.pareja,
    required this.onEscribir,
    required this.onAdivinar,
  });

  /// La primera es la más nueva. Null mientras carga.
  final List<Verdades>? partidas;
  final String yo;
  final String pareja;
  final Future<void> Function(List<String> frases, int mentira) onEscribir;
  final Future<void> Function(Verdades partida, int cual) onAdivinar;

  @override
  State<VerdadesView> createState() => _VerdadesViewState();
}

class _VerdadesViewState extends State<VerdadesView> {
  bool _escribiendo = false;
  bool _ocupado = false;
  int? _elegida;

  void _aviso(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t)));

  Future<void> _adivinar(Verdades p) async {
    final cual = _elegida;
    if (cual == null) return;
    setState(() => _ocupado = true);
    try {
      await widget.onAdivinar(p, cual);
      if (mounted) setState(() => _elegida = null);
    } catch (_) {
      _aviso('No se pudo guardar. Prueba otra vez.');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _escribir(List<String> frases, int mentira) async {
    setState(() => _ocupado = true);
    try {
      await widget.onEscribir(frases, mentira);
      if (!mounted) return;
      setState(() => _escribiendo = false);
      _aviso('¡Listo! Le avisamos a ${widget.pareja}.');
    } catch (_) {
      _aviso('No se pudo guardar. Prueba otra vez.');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final partidas = widget.partidas;
    final p = partidas?.firstOrNull;
    final Widget cuerpo;
    if (partidas == null) {
      cuerpo = const Center(child: CircularProgressIndicator());
    } else if (_escribiendo) {
      cuerpo = _Escribir(
        ocupado: _ocupado,
        pareja: widget.pareja,
        onListo: _escribir,
        onCancelar: () => setState(() => _escribiendo = false),
      );
    } else {
      cuerpo = ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          ..._partida(p),
          const SizedBox(height: 20),
          _Marcador(partidas: partidas, yo: widget.yo, pareja: widget.pareja),
        ],
      );
    }
    return Scaffold(
      backgroundColor: AppTheme.crema,
      appBar: AppBar(
        title: const Text(
          'Dos verdades y una mentira',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(child: cuerpo),
    );
  }

  List<Widget> _partida(Verdades? p) {
    final yo = widget.yo;
    final pareja = widget.pareja;
    final botonNueva = FilledButton(
      key: const Key('verdades-escribir'),
      onPressed: () => setState(() => _escribiendo = true),
      style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
      child: Text(p == null ? 'Escribir las mías' : 'Ahora escribo las mías'),
    );
    if (p == null) {
      return [
        const _Titulo('¿Quién conoce mejor al otro?'),
        _Texto(
          'Escribe tres cosas sobre ti: dos verdades y una mentira. $pareja '
          'tiene que adivinar cuál es la mentira. Después le toca a '
          '$pareja.',
        ),
        const SizedBox(height: 16),
        botonNueva,
      ];
    }
    if (!p.terminada && p.de == yo) {
      return [
        _Titulo('Esperando que $pareja adivine'),
        _Texto('Te avisamos cuando elija. Esto fue lo que escribiste:'),
        const SizedBox(height: 12),
        for (var i = 0; i < 3; i++)
          _Frase(
            texto: p.frases[i],
            etiqueta: i == p.mentira ? 'Tu mentira' : 'Verdad',
            mentira: i == p.mentira,
          ),
      ];
    }
    if (!p.terminada) {
      return [
        _Titulo('$pareja escribió tres cosas sobre sí'),
        _Texto('Dos son verdad y una es mentira. ¿Cuál es la mentira?'),
        const SizedBox(height: 12),
        for (var i = 0; i < 3; i++)
          _Frase(
            key: Key('verdades-frase-$i'),
            texto: p.frases[i],
            elegida: _elegida == i,
            onTap: _ocupado ? null : () => setState(() => _elegida = i),
          ),
        const SizedBox(height: 12),
        FilledButton(
          key: const Key('verdades-adivinar'),
          onPressed: _elegida == null || _ocupado ? null : () => _adivinar(p),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
          child: const Text('Esa es la mentira'),
        ),
      ];
    }
    final mia = p.de == yo;
    final titulo = mia
        ? (p.descubierta
              ? '$pareja descubrió tu mentira'
              : '¡$pareja cayó! No descubrió tu mentira')
        : (p.descubierta
              ? '¡Descubriste la mentira!'
              : '¡Caíste! La mentira era otra');
    return [
      _Titulo(titulo),
      const SizedBox(height: 8),
      for (var i = 0; i < 3; i++)
        _Frase(
          texto: p.frases[i],
          etiqueta: [
            i == p.mentira ? 'Mentira' : 'Verdad',
            if (i == p.respuesta) mia ? 'eligió $pareja' : 'elegiste',
          ].join(' · '),
          mentira: i == p.mentira,
          elegida: i == p.respuesta,
        ),
      const SizedBox(height: 16),
      botonNueva,
    ];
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
      key: const Key('verdades-titulo'),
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

/// Una de las tres frases, como tarjeta.
class _Frase extends StatelessWidget {
  const _Frase({
    super.key,
    required this.texto,
    this.etiqueta,
    this.mentira = false,
    this.elegida = false,
    this.onTap,
  });

  final String texto;
  final String? etiqueta;
  final bool mentira;
  final bool elegida;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final revelada = etiqueta != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: elegida && !revelada
            ? AppTheme.azul
            : revelada && mentira
            ? AppTheme.amarillo.withValues(alpha: 0.45)
            : Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: elegida ? AppTheme.azul : const Color(0xFFE6DFD3),
                width: elegida ? 2.5 : 1.5,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (etiqueta case final e?)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      e.toUpperCase(),
                      style: TextStyle(
                        color: mentira ? AppTheme.azul : AppTheme.gris,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                Text(
                  texto,
                  style: TextStyle(
                    color: elegida && !revelada
                        ? AppTheme.crema
                        : AppTheme.azul,
                    fontSize: 16,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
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

/// Cuántas mentiras descubrió cada uno.
class _Marcador extends StatelessWidget {
  const _Marcador({
    required this.partidas,
    required this.yo,
    required this.pareja,
  });

  final List<Verdades> partidas;
  final String yo;
  final String pareja;

  @override
  Widget build(BuildContext context) {
    final jugadas = partidas.where((p) => p.terminada).length;
    if (jugadas == 0) return const SizedBox();
    final (mias, suyas) = Verdades.marcador(partidas, yo);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Mentiras descubiertas',
            style: TextStyle(color: AppTheme.azul, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Tú: $mias · $pareja: $suyas · en $jugadas '
            '${jugadas == 1 ? 'partida' : 'partidas'}',
            key: const Key('verdades-marcador'),
            style: const TextStyle(color: AppTheme.gris),
          ),
        ],
      ),
    );
  }
}

/// Escribir dos verdades y una mentira.
class _Escribir extends StatefulWidget {
  const _Escribir({
    required this.ocupado,
    required this.pareja,
    required this.onListo,
    required this.onCancelar,
  });

  final bool ocupado;
  final String pareja;
  final Future<void> Function(List<String> frases, int mentira) onListo;
  final VoidCallback onCancelar;

  @override
  State<_Escribir> createState() => _EscribirState();
}

class _EscribirState extends State<_Escribir> {
  final _control = List.generate(3, (_) => TextEditingController());
  int? _mentira;

  @override
  void initState() {
    super.initState();
    for (final c in _control) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in _control) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _listo =>
      _mentira != null && _control.every((c) => c.text.trim().isNotEmpty);

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
    children: [
      const _Titulo('Escribe tres cosas sobre ti'),
      _Texto(
        'Dos verdades y una mentira. Marca cuál es la mentira: '
        '${widget.pareja} no la va a ver. Ideas: algo de cuando eras '
        'niño, una comida, un lugar donde estuviste.',
      ),
      const SizedBox(height: 14),
      for (var i = 0; i < 3; i++) ...[
        TextField(
          key: Key('verdades-campo-$i'),
          controller: _control[i],
          maxLength: Verdades.maxFrase,
          minLines: 1,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Cosa ${i + 1}',
            filled: true,
            fillColor: Colors.white,
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: ChoiceChip(
            key: Key('verdades-mentira-$i'),
            label: Text(_mentira == i ? 'Esta es la mentira' : 'Es la mentira'),
            selected: _mentira == i,
            selectedColor: AppTheme.amarillo.withValues(alpha: 0.6),
            onSelected: (_) => setState(() => _mentira = i),
          ),
        ),
        const SizedBox(height: 10),
      ],
      FilledButton(
        key: const Key('verdades-mandar'),
        onPressed: !_listo || widget.ocupado
            ? null
            : () => widget.onListo([
                for (final c in _control) c.text.trim(),
              ], _mentira!),
        style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
        child: Text('Mandárselas a ${widget.pareja}'),
      ),
      TextButton(onPressed: widget.onCancelar, child: const Text('Cancelar')),
    ],
  );
}
