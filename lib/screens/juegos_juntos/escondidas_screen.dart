import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../models/app_user.dart';
import '../../models/casita.dart';
import '../../models/couple.dart';
import '../../services/mas_juegos_service.dart';
import '../../theme.dart';
import '../casita/cuarto.dart';
import 'festejo.dart';

/// Escondidas del gatito bebé, con Firebase.
class EscondidasScreen extends StatefulWidget {
  const EscondidasScreen({
    super.key,
    required this.me,
    required this.couple,
    this.partner,
  });

  final AppUser me;
  final Couple couple;
  final AppUser? partner;

  @override
  State<EscondidasScreen> createState() => _EscondidasScreenState();
}

class _EscondidasScreenState extends State<EscondidasScreen> {
  final _svc = MasJuegosService.instance;
  final _cobradas = <String>{};
  late final _stream = _svc.watchEscondidas(widget.couple.id);

  void _alVer(List<Escondidas> partidas) {
    final uid = widget.me.uid;
    final p = partidas.firstOrNull;
    if (p == null || !p.puedeCobrar(uid) || !_cobradas.add(p.id)) return;
    _svc
        .cobrarEscondidas(widget.couple.id, uid, p.id)
        .then(
          (n) {
            if (!mounted) return;
            festejarJuntos(
              context,
              coupleId: widget.couple.id,
              uid: uid,
              titulo: p.encontrado
                  ? '¡Encontraron al gatito!'
                  : '¡Qué buen escondite!',
              ganado: n,
            );
          },
          onError: (_) {
            _cobradas.remove(p.id);
          },
        );
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Escondidas>>(
    stream: _stream,
    builder: (context, snap) {
      if (snap.data case final l?) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _alVer(l));
      }
      return EscondidasView(
        partidas: snap.data,
        yo: widget.me.uid,
        pareja: widget.partner?.name ?? 'Tu pareja',
        onEsconder: (lugar, bebe) =>
            _svc.esconder(widget.couple.id, widget.me.uid, lugar, bebe),
        onBuscar: (p, lugar) => _svc.buscar(widget.couple.id, p.id, lugar),
      );
    },
  );
}

/// Escondidas sin Firebase (pruebas y capturas).
class EscondidasView extends StatefulWidget {
  const EscondidasView({
    super.key,
    required this.partidas,
    required this.yo,
    required this.pareja,
    required this.onEsconder,
    required this.onBuscar,
  });

  /// La primera es la más nueva. Null mientras carga.
  final List<Escondidas>? partidas;
  final String yo;
  final String pareja;
  final Future<void> Function(int lugar, String bebe) onEsconder;
  final Future<void> Function(Escondidas partida, int lugar) onBuscar;

  @override
  State<EscondidasView> createState() => _EscondidasViewState();
}

class _EscondidasViewState extends State<EscondidasView> {
  bool _escondiendo = false;
  bool _ocupado = false;
  int? _lugar;
  String _bebe =
      Escondidas.bebes[math.Random().nextInt(Escondidas.bebes.length)];

  void _aviso(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t)));

  Future<void> _esconder() async {
    final lugar = _lugar;
    if (lugar == null) return;
    setState(() => _ocupado = true);
    try {
      await widget.onEsconder(lugar, _bebe);
      if (!mounted) return;
      setState(() {
        _escondiendo = false;
        _lugar = null;
      });
      _aviso('¡Listo! Le avisamos a ${widget.pareja} que lo busque.');
    } catch (_) {
      _aviso('No se pudo guardar. Prueba otra vez.');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _buscar(Escondidas p, int lugar) async {
    if (p.intentos.contains(lugar)) return;
    setState(() => _ocupado = true);
    try {
      await widget.onBuscar(p, lugar);
      if (!mounted) return;
      final quedan = p.quedan - 1;
      if (lugar != p.escondite && quedan > 0) {
        _aviso(
          '${p.pista(lugar)}. Te ${quedan == 1 ? 'queda 1 intento' : 'quedan $quedan intentos'}.',
        );
      }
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
          'Escondidas',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: partidas == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: _escondiendo
                    ? _esconderVista()
                    : _partida(partidas.firstOrNull, partidas),
              ),
      ),
    );
  }

  Widget _botonEsconder(bool primera) => FilledButton(
    key: const Key('escondidas-esconder'),
    onPressed: () => setState(() => _escondiendo = true),
    style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
    child: Text(primera ? 'Esconder a un gatito' : 'Ahora lo escondo yo'),
  );

  List<Widget> _esconderVista() => [
    const _Titulo('¿Dónde lo escondes?'),
    _Texto(
      'Elige un gatito bebé y toca el lugar donde se va a esconder. '
      '${widget.pareja} tiene 3 intentos para encontrarlo.',
    ),
    const SizedBox(height: 12),
    SizedBox(
      height: 64,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final b in Escondidas.bebes)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InkWell(
                key: Key('escondidas-bebe-$b'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _bebe = b),
                child: Container(
                  width: 64,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _bebe == b
                          ? AppTheme.azul
                          : const Color(0xFFE6DFD3),
                      width: _bebe == b ? 2.5 : 1.5,
                    ),
                  ),
                  child: _Bebe(b),
                ),
              ),
            ),
        ],
      ),
    ),
    const SizedBox(height: 14),
    _Cuadricula(
      celda: (i) => _Lugar(
        key: Key('escondidas-lugar-$i'),
        i: i,
        elegido: _lugar == i,
        bebe: _lugar == i ? _bebe : null,
        onTap: () => setState(() => _lugar = i),
      ),
    ),
    const SizedBox(height: 14),
    FilledButton(
      key: const Key('escondidas-listo'),
      onPressed: _lugar == null || _ocupado ? null : _esconder,
      style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
      child: Text(
        _lugar == null
            ? 'Toca un lugar'
            : 'Esconderlo ${Escondidas.escondites[_lugar!].donde}',
      ),
    ),
    TextButton(
      onPressed: () => setState(() {
        _escondiendo = false;
        _lugar = null;
      }),
      child: const Text('Cancelar'),
    ),
  ];

  List<Widget> _partida(Escondidas? p, List<Escondidas> partidas) {
    final yo = widget.yo;
    final pareja = widget.pareja;
    if (p == null) {
      return [
        const _Titulo('¿Dónde está el gatito?'),
        _Texto(
          'Esconde a un gatito bebé en la casita: detrás del sofá, en la '
          'tina, arriba del árbol… $pareja tiene 3 intentos para '
          'encontrarlo, con pistas de frío o caliente. Después le toca '
          'esconderlo a $pareja.',
        ),
        const SizedBox(height: 16),
        _botonEsconder(true),
      ];
    }
    final mia = p.por == yo;
    final buscando = !p.terminada;
    final String titulo;
    final String texto;
    if (buscando && mia) {
      titulo = 'Esperando que $pareja lo busque';
      texto = p.intentos.isEmpty
          ? 'Lo escondiste ${Escondidas.escondites[p.escondite].donde}. '
                'Te avisamos cuando lo encuentre (o no).'
          : '$pareja ya buscó ${p.intentos.length} '
                '${p.intentos.length == 1 ? 'vez' : 'veces'}. '
                'Le ${p.quedan == 1 ? 'queda 1 intento' : 'quedan ${p.quedan} intentos'}.';
    } else if (buscando) {
      titulo = '$pareja escondió a un gatito bebé';
      texto = p.intentos.isEmpty
          ? 'Tienes 3 intentos. Toca un lugar para buscar.'
          : '${p.pista(p.intentos.last)}. Te '
                '${p.quedan == 1 ? 'queda 1 intento' : 'quedan ${p.quedan} intentos'}.';
    } else if (mia) {
      titulo = p.encontrado
          ? '$pareja lo encontró'
          : '¡$pareja no lo encontró!';
      texto = p.encontrado
          ? 'Lo encontró en ${p.intentos.length} '
                '${p.intentos.length == 1 ? 'intento' : 'intentos'}.'
          : 'Estaba ${Escondidas.escondites[p.escondite].donde}. '
                '¡Buen escondite!';
    } else {
      titulo = p.encontrado ? '¡Lo encontraste!' : '¡No lo encontraste!';
      texto = 'Estaba ${Escondidas.escondites[p.escondite].donde}.';
    }
    final (mias, suyas) = Escondidas.marcador(partidas, yo);
    final jugadas = partidas.where((x) => x.terminada).length;
    final veBebe = mia || p.terminada;
    return [
      _Titulo(titulo),
      _Texto(texto),
      const SizedBox(height: 14),
      _Cuadricula(
        celda: (i) {
          final tocado = p.intentos.contains(i);
          return _Lugar(
            key: Key('escondidas-lugar-$i'),
            i: i,
            bebe: veBebe && i == p.escondite ? p.bebe : null,
            pista: tocado && i != p.escondite ? p.pista(i) : null,
            tocado: tocado,
            onTap: buscando && !mia && !tocado && !_ocupado
                ? () => _buscar(p, i)
                : null,
          );
        },
      ),
      if (p.terminada) ...[const SizedBox(height: 16), _botonEsconder(false)],
      if (jugadas > 0) ...[
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            'Gatitos encontrados: tú $mias · $pareja $suyas',
            key: const Key('escondidas-marcador'),
            style: const TextStyle(color: AppTheme.gris),
          ),
        ),
      ],
    ];
  }
}

class _Cuadricula extends StatelessWidget {
  const _Cuadricula({required this.celda});
  final Widget Function(int i) celda;

  @override
  Widget build(BuildContext context) => GridView.count(
    crossAxisCount: 3,
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    mainAxisSpacing: 8,
    crossAxisSpacing: 8,
    childAspectRatio: 0.85,
    children: [for (var i = 0; i < Escondidas.escondites.length; i++) celda(i)],
  );
}

/// Un escondite: el dibujo de la cosa, su nombre y, si ya se buscó ahí,
/// la pista.
class _Lugar extends StatelessWidget {
  const _Lugar({
    super.key,
    required this.i,
    this.bebe,
    this.pista,
    this.elegido = false,
    this.tocado = false,
    this.onTap,
  });

  final int i;
  final String? bebe;
  final String? pista;
  final bool elegido;
  final bool tocado;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final e = Escondidas.escondites[i];
    final cosa = Catalogo.porId(e.cosa);
    return Material(
      color: elegido ? AppTheme.amarillo.withValues(alpha: 0.45) : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: elegido ? AppTheme.azul : const Color(0xFFE6DFD3),
              width: elegido ? 2.5 : 1.5,
            ),
          ),
          child: Column(
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Opacity(
                      opacity: tocado && bebe == null ? 0.35 : 1,
                      child: cosa == null
                          ? const SizedBox()
                          : RecorteCasita(capas: [cosa.asset], zona: cosa.zona),
                    ),
                    if (bebe case final b?)
                      Align(
                        alignment: Alignment.bottomRight,
                        child: SizedBox(width: 40, height: 36, child: _Bebe(b)),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                pista ?? e.nombre,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: pista != null ? AppTheme.gris : AppTheme.azul,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bebe extends StatelessWidget {
  const _Bebe(this.bebe);
  final String bebe;

  @override
  Widget build(BuildContext context) => Image.asset(
    Casita.asset('bebe_${bebe}_a'),
    fit: BoxFit.contain,
    filterQuality: FilterQuality.none,
    errorBuilder: (_, _, _) => const SizedBox(),
  );
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 4),
    child: Text(
      texto,
      key: const Key('escondidas-titulo'),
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
