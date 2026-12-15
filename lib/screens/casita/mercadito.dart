import 'package:material_ui/material_ui.dart';

import '../../models/casita.dart';
import '../../models/mercadito.dart';
import '../../theme.dart';
import '../../widgets/texto_doodle.dart';
import 'cocina_screen.dart';
import 'cuarto.dart';

/// El antojo en la cocina: lo que a uno se le antoja y le pidió a la
/// pareja. Si lo cocinan juntos, ganan [Antojo.bonus] pescaditos extra.
class AntojoCard extends StatelessWidget {
  const AntojoCard({
    super.key,
    required this.antojo,
    required this.mio,
    required this.pareja,
    required this.puedeCocinar,
    required this.ocupado,
    this.faltan = const {},
    this.onCocinar,
    this.onComprarFalta,
    this.onQuitar,
  });

  final Antojo antojo;

  /// Es mi antojo (lo pedí yo).
  final bool mio;
  final String pareja;
  final bool puedeCocinar;
  final bool ocupado;

  /// Lo que les falta para cocinarlo.
  final Map<Ingrediente, int> faltan;
  final VoidCallback? onCocinar;
  final VoidCallback? onComprarFalta;
  final VoidCallback? onQuitar;

  @override
  Widget build(BuildContext context) {
    final nombre = antojo.receta.nombre;
    final costo = [
      for (final e in faltan.entries) Mercadito.precio(e.key) * e.value,
    ].fold(0, (a, b) => a + b);
    return Card(
      key: const Key('antojo-card'),
      color: const Color(0xFFFFF3DC),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 52,
                  height: 48,
                  child: RecorteCasita(
                    capas: [Casita.asset('plato_${antojo.receta.dibujo}')],
                    zona: CocinaView.zonaPlato,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextoDoodle(
                    mio
                        ? '🤤 Le dijiste a $pareja que se te antoja $nombre. '
                              'Si lo cocinan juntos, ganan ${Antojo.bonus} '
                              'pescaditos extra.'
                        : '🤤 A $pareja se le antoja $nombre. Cocínenlo '
                              'juntos y ganan ${Antojo.bonus} pescaditos '
                              'extra.',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            if (faltan.isNotEmpty) ...[
              const SizedBox(height: 8),
              TextoDoodle(
                'Les falta: ${[for (final e in faltan.entries) '${e.value} ${e.key.emoji}'].join(' · ')}',
                style: const TextStyle(color: AppTheme.gris, fontSize: 13),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [
                if (onQuitar != null)
                  OutlinedButton(
                    key: const Key('antojo-quitar'),
                    onPressed: ocupado ? null : onQuitar,
                    child: Text(mio ? 'Ya no se me antoja' : 'Ahora no'),
                  ),
                if (puedeCocinar && onCocinar != null)
                  FilledButton(
                    key: const Key('antojo-cocinar'),
                    onPressed: ocupado ? null : onCocinar,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 40),
                    ),
                    child: const Text('Ponerlo en la olla'),
                  )
                else if (faltan.isNotEmpty && onComprarFalta != null)
                  FilledButton(
                    key: const Key('antojo-comprar'),
                    onPressed: ocupado ? null : onComprarFalta,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 40),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Comprar lo que falta · '),
                        Pescaditos(costo, tamano: 13, color: Colors.white),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Elegir qué se te antoja (de las recetas que tienen). Devuelve la receta
/// o null si no eligió nada.
Future<Receta?> elegirAntojo(
  BuildContext context,
  List<Receta> recetas,
  String pareja,
) {
  return showModalBottomSheet<Receta>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.92,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Text(
            '¿Qué se te antoja?',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(color: AppTheme.azul, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          TextoDoodle(
            'Le avisamos a $pareja. Si lo cocinan juntos, ganan '
            '${Antojo.bonus} pescaditos extra 🐟',
            style: const TextStyle(color: AppTheme.gris, fontSize: 13),
          ),
          const SizedBox(height: 8),
          for (final r in recetas)
            ListTile(
              key: Key('antojo-${r.name}'),
              contentPadding: EdgeInsets.zero,
              leading: SizedBox(
                width: 44,
                height: 40,
                child: RecorteCasita(
                  capas: [Casita.asset('plato_${r.dibujo}')],
                  zona: CocinaView.zonaPlato,
                ),
              ),
              title: Text(CocinaView.mayuscula(r.nombre)),
              onTap: () => Navigator.of(context).pop(r),
            ),
        ],
      ),
    ),
  );
}

/// Abre el mercadito: cada ingrediente suelto, con su precio. [onComprar]
/// devuelve true si se pudo comprar (y el mercadito suma uno a la vista).
Future<void> abrirMercadito(
  BuildContext context, {
  required EstadoCasita estado,
  required Future<bool> Function(Ingrediente) onComprar,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.92,
      builder: (context, scroll) =>
          MercaditoView(estado: estado, onComprar: onComprar, scroll: scroll),
    ),
  );
}

class MercaditoView extends StatefulWidget {
  const MercaditoView({
    super.key,
    required this.estado,
    required this.onComprar,
    this.scroll,
  });

  final EstadoCasita estado;
  final Future<bool> Function(Ingrediente) onComprar;
  final ScrollController? scroll;

  @override
  State<MercaditoView> createState() => _MercaditoViewState();
}

class _MercaditoViewState extends State<MercaditoView> {
  /// Lo que se compró con el mercadito abierto (la vista no se recarga).
  final _compradas = <Ingrediente, int>{};
  var _gastado = 0;
  Ingrediente? _comprando;

  int get _libres => widget.estado.libres - _gastado;

  Future<void> _comprar(Ingrediente i) async {
    setState(() => _comprando = i);
    final ok = await widget.onComprar(i);
    if (!mounted) return;
    setState(() {
      _comprando = null;
      if (ok) {
        _compradas[i] = (_compradas[i] ?? 0) + 1;
        _gastado += Mercadito.precio(i);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    Widget fila(Ingrediente i) {
      final precio = Mercadito.precio(i);
      final hay = widget.estado.hay(i) + (_compradas[i] ?? 0);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            EmojiDoodle(i.emoji, size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    CocinaView.mayuscula(i.uno),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    hay == 0 ? 'No tienen' : 'Tienen ${i.cuantos(hay)}',
                    style: const TextStyle(color: AppTheme.gris, fontSize: 12),
                  ),
                ],
              ),
            ),
            FilledButton.tonal(
              key: Key('mercado-${i.name}'),
              onPressed: _comprando != null || _libres < precio
                  ? null
                  : () => _comprar(i),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              child: _comprando == i
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('+1 · '),
                        Pescaditos(precio, tamano: 13),
                      ],
                    ),
            ),
          ],
        ),
      );
    }

    final venden = Mercadito.venden;
    return ListView(
      controller: widget.scroll,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Mercadito',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: AppTheme.azul,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Pescaditos(
              _libres,
              key: const Key('mercado-libres'),
              color: AppTheme.azul,
            ),
          ],
        ),
        const SizedBox(height: 4),
        const TextoDoodle(
          '🧺 Si les falta algo, cómprenlo suelto. Sale un poco más caro '
          'que la caja del repartidor de los lunes.',
          style: TextStyle(color: AppTheme.gris, fontSize: 13),
        ),
        const SizedBox(height: 12),
        Text(
          'Del repartidor',
          style: TextStyle(color: AppTheme.azul, fontWeight: FontWeight.w700),
        ),
        for (final i in venden)
          if (i.delRepartidor) fila(i),
        const SizedBox(height: 12),
        Text(
          'Del huerto',
          style: TextStyle(color: AppTheme.azul, fontWeight: FontWeight.w700),
        ),
        for (final i in venden)
          if (!i.delRepartidor) fila(i),
      ],
    );
  }
}

/// La oferta del día en la tienda: una cosa con descuento, la misma para
/// los dos.
class OfertaDelDiaCard extends StatelessWidget {
  const OfertaDelDiaCard({
    super.key,
    required this.cosa,
    required this.yaLaCompraron,
    required this.alcanza,
    required this.dibujo,
    required this.onComprar,
  });

  final Cosa cosa;
  final bool yaLaCompraron;
  final bool alcanza;

  /// El dibujito de la cosa (el mismo de la vitrina).
  final Widget dibujo;
  final VoidCallback? onComprar;

  @override
  Widget build(BuildContext context) {
    final precio = OfertaDelDia.precio(cosa);
    return Card(
      key: const Key('oferta-card'),
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppTheme.amarillo, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            SizedBox(
              width: 76,
              height: 76,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppTheme.crema,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Padding(padding: const EdgeInsets.all(4), child: dibujo),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextoDoodle(
                    '🏷️ Oferta del día · −${OfertaDelDia.descuento} %',
                    style: TextStyle(
                      color: AppTheme.azul,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    cosa.nombre,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Opacity(
                        opacity: 0.5,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Pescaditos(cosa.precio, tamano: 12),
                            Positioned.fill(
                              child: Center(
                                child: Container(
                                  height: 1.5,
                                  color: AppTheme.gris,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Pescaditos(precio, tamano: 15, color: AppTheme.azul),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (yaLaCompraron)
              TextoDoodle(
                '¡Ya la\naprovecharon! ✓',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF3F8A5A),
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              )
            else
              FilledButton(
                key: const Key('oferta-comprar'),
                onPressed: alcanza ? onComprar : null,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                child: const Text('Comprar'),
              ),
          ],
        ),
      ),
    );
  }
}
