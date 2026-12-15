import 'package:material_ui/material_ui.dart';

import '../../models/app_user.dart';
import '../../models/couple.dart';
import '../../services/palabra_service.dart';
import '../../theme.dart';
import 'festejo.dart';

/// La palabra del día para dos, con Firebase.
class PalabraScreen extends StatefulWidget {
  const PalabraScreen({
    super.key,
    required this.me,
    required this.couple,
    this.partner,
  });

  final AppUser me;
  final Couple couple;
  final AppUser? partner;

  @override
  State<PalabraScreen> createState() => _PalabraScreenState();
}

class _PalabraScreenState extends State<PalabraScreen> {
  final _svc = PalabraService.instance;
  final _cobradas = <String>{};
  late final _stream = _svc.watchHoy(widget.couple.id);

  void _alVer(PalabraDelDia p) {
    final uid = widget.me.uid;
    if (!p.puedeCobrar(uid) || !_cobradas.add(p.dia)) return;
    _svc
        .cobrarPalabra(widget.couple.id, uid, p.dia)
        .then(
          (n) {
            if (!mounted) return;
            festejarJuntos(
              context,
              coupleId: widget.couple.id,
              uid: uid,
              titulo: '¡Terminaron la palabra del día!',
              ganado: n,
            );
          },
          onError: (_) {
            _cobradas.remove(p.dia);
          },
        );
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<PalabraDelDia?>(
    stream: _stream,
    builder: (context, snap) {
      final p = snap.data;
      if (p != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _alVer(p));
      }
      final dia = PalabraService.hoy();
      return PalabraView(
        cargando: snap.connectionState == ConnectionState.waiting,
        partida:
            p ?? PalabraDelDia(dia: dia, palabra: PalabraDelDia.palabraDe(dia)),
        yo: widget.me.uid,
        parejaUid: widget.partner?.uid,
        pareja: widget.partner?.name ?? 'Tu pareja',
        onIntentar: (w) => _svc.intentar(widget.couple.id, widget.me.uid, w, [
          widget.me.uid,
          ?widget.partner?.uid,
        ]),
      );
    },
  );
}

/// La palabra del día sin Firebase (para las pruebas y las capturas).
class PalabraView extends StatefulWidget {
  const PalabraView({
    super.key,
    required this.partida,
    required this.yo,
    required this.pareja,
    required this.onIntentar,
    this.parejaUid,
    this.cargando = false,
  });

  final PalabraDelDia partida;
  final String yo;
  final String pareja;
  final String? parejaUid;
  final Future<void> Function(String intento) onIntentar;
  final bool cargando;

  @override
  State<PalabraView> createState() => _PalabraViewState();
}

class _PalabraViewState extends State<PalabraView> {
  String _escrito = '';
  bool _mandando = false;

  PalabraDelDia get _p => widget.partida;

  void _aviso(String texto) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texto)));

  void _tecla(String t) {
    if (_p.termino(widget.yo) || _mandando || widget.cargando) return;
    setState(() {
      if (t == '⌫') {
        if (_escrito.isNotEmpty) {
          _escrito = _escrito.substring(0, _escrito.length - 1);
        }
      } else if (_escrito.length < PalabraDelDia.letras) {
        _escrito += t;
      }
    });
  }

  Future<void> _enviar() async {
    if (_p.termino(widget.yo) || _mandando) return;
    if (_escrito.length < PalabraDelDia.letras) {
      _aviso('Faltan letras: son ${PalabraDelDia.letras}.');
      return;
    }
    if (_p.de(widget.yo).contains(_escrito)) {
      _aviso('Ya probaste esa palabra.');
      return;
    }
    setState(() => _mandando = true);
    try {
      await widget.onIntentar(_escrito);
      if (mounted) setState(() => _escrito = '');
    } catch (_) {
      _aviso('No se pudo guardar. Prueba otra vez.');
    } finally {
      if (mounted) setState(() => _mandando = false);
    }
  }

  String get _estadoPareja {
    final otro = widget.parejaUid;
    final n = otro == null ? 0 : _p.de(otro).length;
    if (otro == null) return '';
    if (_p.adivino(otro)) {
      return '${widget.pareja} ya la adivinó en '
          '${n == 1 ? '1 intento' : '$n intentos'}.';
    }
    if (_p.termino(otro)) return '${widget.pareja} no la sacó esta vez.';
    if (n == 0) return '${widget.pareja} todavía no juega.';
    return '${widget.pareja} va en $n de ${PalabraDelDia.maxIntentos} '
        'intentos.';
  }

  @override
  Widget build(BuildContext context) {
    final yo = widget.yo;
    final mios = _p.de(yo);
    final termine = _p.termino(yo);
    final otro = widget.parejaUid;
    final mensaje = !termine
        ? 'La misma palabra secreta para los dos. Tienes '
              '${PalabraDelDia.maxIntentos} intentos.'
        : _p.adivino(yo)
        ? '¡La adivinaste en '
              '${mios.length == 1 ? '1 intento' : '${mios.length} intentos'}!'
        : 'Esta vez no salió. La palabra era ${_p.palabra}.';
    return Scaffold(
      backgroundColor: AppTheme.crema,
      appBar: AppBar(
        title: const Text(
          'La palabra del día',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            key: const Key('palabra-ayuda'),
            tooltip: '¿Cómo se juega?',
            icon: const Icon(Icons.help_outline),
            onPressed: () => mostrarAyudaPalabra(context),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                children: [
                  Text(
                    mensaje,
                    key: const Key('palabra-mensaje'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: termine ? AppTheme.azul : AppTheme.gris,
                      fontWeight: termine ? FontWeight.w700 : null,
                      fontSize: 15,
                    ),
                  ),
                  if (mios.isEmpty && !termine)
                    Center(
                      child: TextButton(
                        key: const Key('palabra-como-se-juega'),
                        onPressed: () => mostrarAyudaPalabra(context),
                        child: const Text('¿Cómo se juega? Toca aquí'),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Center(
                    child: Tablero(
                      intentos: mios,
                      secreta: _p.palabra,
                      escribiendo: termine ? null : _escrito,
                    ),
                  ),
                  if (otro != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      _estadoPareja,
                      key: const Key('palabra-pareja'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppTheme.gris),
                    ),
                    if (_p.de(otro).isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Center(
                        child: Tablero(
                          intentos: _p.de(otro),
                          secreta: _p.palabra,
                          // Mientras juegas, solo los colores: sin spoilers.
                          conLetras: termine,
                          chico: true,
                        ),
                      ),
                      if (!termine)
                        const Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Text(
                            'Sus letras se ven cuando termines.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppTheme.gris,
                              fontSize: 12,
                            ),
                          ),
                        ),
                    ],
                  ],
                  if (termine && !_p.terminada && otro != null)
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: Text(
                        'Cuando los dos terminen, ganan pescaditos para la '
                        'casita. Mañana hay otra palabra.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.gris, fontSize: 13),
                      ),
                    ),
                ],
              ),
            ),
            if (!termine)
              Teclado(
                pistas: PalabraDelDia.teclado(mios, _p.palabra),
                ocupado: _mandando || widget.cargando,
                onTecla: _tecla,
                onEnviar: _enviar,
              ),
          ],
        ),
      ),
    );
  }
}

/// A qué hora cambia la palabra en este celular ("20:00"). La palabra
/// cambia a medianoche en hora universal, igual para los dos.
String horaDeCambio([DateTime? ahora]) {
  final x = (ahora ?? DateTime.now()).toUtc();
  final cambio = DateTime.utc(x.year, x.month, x.day).toLocal();
  String dos(int n) => n.toString().padLeft(2, '0');
  return '${dos(cambio.hour)}:${dos(cambio.minute)}';
}

/// Explica el juego con un ejemplo pintado.
Future<void> mostrarAyudaPalabra(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTheme.crema,
    builder: (_) => const AyudaPalabra(),
  );
}

class AyudaPalabra extends StatelessWidget {
  const AyudaPalabra({super.key});

  Widget _ejemplo(String palabra, int marcada, Pista pista, String texto) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var i = 0; i < palabra.length; i++)
                Container(
                  width: 36,
                  height: 36,
                  margin: const EdgeInsets.only(right: 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == marcada ? _fondo(pista) : Colors.white,
                    borderRadius: BorderRadius.circular(6),
                    border: i == marcada
                        ? null
                        : Border.all(color: const Color(0xFFDCD6CC), width: 2),
                  ),
                  child: Text(
                    palabra[i],
                    style: TextStyle(
                      color: i == marcada ? _letra(pista) : AppTheme.azul,
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(texto, style: const TextStyle(fontSize: 14, height: 1.3)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final azul = AppTheme.azul;
    return SafeArea(
      child: DefaultTextStyle.merge(
        style: TextStyle(color: azul),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '¿Cómo se juega?',
                style: TextStyle(
                  color: azul,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Hay una palabra secreta de 5 letras. Tienes '
                '${PalabraDelDia.maxIntentos} intentos para adivinarla.',
                style: TextStyle(fontSize: 14, height: 1.3),
              ),
              const SizedBox(height: 8),
              const Text(
                '1. Escribe cualquier palabra de 5 letras con el teclado.\n'
                '2. Toca "Probar".\n'
                '3. Las casillas se pintan de colores. Los colores te dicen '
                'qué tan cerca estás.\n'
                '4. Usa esas pistas en el siguiente intento.',
                style: TextStyle(fontSize: 14, height: 1.4),
              ),
              _ejemplo(
                'GATOS',
                0,
                Pista.bien,
                'Azul: la G está en la palabra y en ese mismo lugar.',
              ),
              _ejemplo(
                'LUNAR',
                2,
                Pista.otroLugar,
                'Amarillo: la N está en la palabra, pero en otro lugar.',
              ),
              _ejemplo(
                'PERRO',
                1,
                Pista.noEsta,
                'Gris: la E no está en la palabra.',
              ),
              const SizedBox(height: 14),
              const Text(
                'El teclado también se pinta, para que sepas qué letras '
                'ya probaste.',
                style: TextStyle(fontSize: 14, height: 1.3),
              ),
              const SizedBox(height: 14),
              Text(
                'Juntos',
                style: TextStyle(
                  color: azul,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '• Los dos tienen la misma palabra.\n'
                '• Mientras juegas, de tu pareja ves solo los colores. '
                'Sus letras se ven cuando termines.\n'
                '• Cuando los dos terminan, ganan pescaditos para la casita.\n'
                '• Hay una palabra nueva cada día. Cambia a las '
                '${horaDeCambio()}.',
                style: const TextStyle(fontSize: 14, height: 1.4),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('¡Entendido!'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Color _fondo(Pista? p) => switch (p) {
  Pista.bien => AppTheme.azul,
  Pista.otroLugar => AppTheme.amarillo,
  Pista.noEsta => const Color(0xFFBDB8B0),
  null => Colors.white,
};

Color _letra(Pista? p) => switch (p) {
  Pista.bien || Pista.noEsta => Colors.white,
  Pista.otroLugar || null => AppTheme.azul,
};

/// Las 6 filas de 5 casillas.
class Tablero extends StatelessWidget {
  const Tablero({
    super.key,
    required this.intentos,
    required this.secreta,
    this.escribiendo,
    this.conLetras = true,
    this.chico = false,
  });

  final List<String> intentos;
  final String secreta;

  /// Lo que va escribiendo en la fila de ahora (null si ya terminó).
  final String? escribiendo;
  final bool conLetras;
  final bool chico;

  @override
  Widget build(BuildContext context) {
    final lado = chico ? 22.0 : 52.0;
    final filas = chico ? intentos.length : PalabraDelDia.maxIntentos;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var f = 0; f < filas; f++)
          Padding(
            padding: EdgeInsets.only(bottom: chico ? 3 : 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < PalabraDelDia.letras; i++)
                  _casilla(f, i, lado),
              ],
            ),
          ),
      ],
    );
  }

  Widget _casilla(int f, int i, double lado) {
    String letra = '';
    Pista? pista;
    if (f < intentos.length) {
      letra = intentos[f][i];
      pista = PalabraDelDia.evaluar(intentos[f], secreta)[i];
    } else if (f == intentos.length && escribiendo != null) {
      letra = i < escribiendo!.length ? escribiendo![i] : '';
    }
    return Container(
      width: lado,
      height: lado,
      margin: EdgeInsets.symmetric(horizontal: chico ? 1.5 : 3),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _fondo(pista),
        borderRadius: BorderRadius.circular(chico ? 4 : 8),
        border: pista == null
            ? Border.all(
                color: letra.isEmpty ? const Color(0xFFDCD6CC) : AppTheme.azul,
                width: 2,
              )
            : null,
      ),
      child: conLetras
          ? Text(
              letra,
              style: TextStyle(
                color: _letra(pista),
                fontSize: chico ? 12 : 24,
                fontWeight: FontWeight.w800,
              ),
            )
          : null,
    );
  }
}

/// El teclado con la Ñ, que se pinta con lo que ya saben de cada letra.
class Teclado extends StatelessWidget {
  const Teclado({
    super.key,
    required this.pistas,
    required this.onTecla,
    required this.onEnviar,
    this.ocupado = false,
  });

  final Map<String, Pista> pistas;
  final ValueChanged<String> onTecla;
  final VoidCallback onEnviar;
  final bool ocupado;

  static const filas = ['QWERTYUIOP', 'ASDFGHJKLÑ', 'ZXCVBNM'];

  @override
  Widget build(BuildContext context) {
    Widget tecla(String t, {int flex = 2, Widget? hijo, VoidCallback? onTap}) {
      final p = pistas[t];
      return Expanded(
        flex: flex,
        child: Padding(
          padding: const EdgeInsets.all(2.5),
          child: Material(
            color: hijo != null ? const Color(0xFFE9E3D9) : _fondo(p),
            borderRadius: BorderRadius.circular(6),
            child: InkWell(
              key: Key('tecla-$t'),
              borderRadius: BorderRadius.circular(6),
              onTap: ocupado ? null : (onTap ?? () => onTecla(t)),
              child: SizedBox(
                height: 48,
                child: Center(
                  child:
                      hijo ??
                      Text(
                        t,
                        style: TextStyle(
                          color: _letra(p),
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      color: AppTheme.crema,
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final f in filas.take(2))
            Row(children: [for (final t in f.split('')) tecla(t)]),
          Row(
            children: [
              tecla(
                'enviar',
                flex: 3,
                onTap: onEnviar,
                hijo: Text(
                  'Probar',
                  style: TextStyle(
                    color: AppTheme.azul,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              for (final t in filas[2].split('')) tecla(t),
              tecla(
                '⌫',
                flex: 3,
                onTap: () => onTecla('⌫'),
                hijo: Text(
                  'Borrar',
                  style: TextStyle(
                    color: AppTheme.azul,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
