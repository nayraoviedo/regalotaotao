import 'package:material_ui/material_ui.dart';

import '../../services/pescaditos_service.dart';
import '../../theme.dart';
import '../../widgets/doodle.dart';
import '../../widgets/texto_doodle.dart';
import 'cuarto.dart';

/// Lo que hace que la casita se sienta viva: notitas en el refri, darles de
/// comer a la pecera y al pajarito, jugar con los juguetes, y la repisa de
/// premios y colecciones.

Widget _tarjeta({required Widget child, Key? key}) => Container(
  key: key,
  padding: const EdgeInsets.all(14),
  decoration: BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
  ),
  child: child,
);

TextStyle get _titulo =>
    TextStyle(color: AppTheme.azul, fontWeight: FontWeight.w700, fontSize: 15);

// ------------------------------------------------------------------ refri
/// Las notitas del refri, con el botón para pegar otra.
class RefriCard extends StatelessWidget {
  const RefriCard({
    super.key,
    required this.notitas,
    required this.yo,
    required this.nombreDe,
    required this.onPegar,
    required this.onQuitar,
  });

  final List<NotitaRefri> notitas;
  final String yo;
  final String Function(String uid) nombreDe;
  final Future<void> Function(String texto) onPegar;
  final Future<void> Function(String id) onQuitar;

  static const _colores = [
    Color(0xFFFFF3B0),
    Color(0xFFD9ECFF),
    Color(0xFFE3F4D7),
    Color(0xFFFFE2C6),
  ];

  Future<void> _escribir(BuildContext context) async {
    final ctrl = TextEditingController();
    final texto = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Una notita para el refri'),
        content: TextField(
          key: const Key('notita-texto'),
          controller: ctrl,
          autofocus: true,
          maxLength: NotitaRefri.largo,
          maxLines: 3,
          minLines: 1,
          decoration: const InputDecoration(
            hintText: 'Te dejé el último pedazo de torta…',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('notita-pegar'),
            onPressed: () => Navigator.pop(context, ctrl.text),
            child: const Text('Pegar'),
          ),
        ],
      ),
    );
    if (texto == null || texto.trim().isEmpty) return;
    try {
      await onPegar(texto);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo pegar. Prueba otra vez.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return _tarjeta(
      key: const Key('refri-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Notitas en el refri', style: _titulo),
          const SizedBox(height: 2),
          Text(
            notitas.isEmpty
                ? 'Déjale un mensajito a tu pareja. Le llega un aviso.'
                : 'Caben ${NotitaRefri.caben}. Al pegar otra, se cae la más '
                      'vieja.',
            style: const TextStyle(color: AppTheme.gris, fontSize: 13),
          ),
          if (notitas.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, n) in notitas.reversed.indexed)
                  _Notita(
                    notita: n,
                    color: _colores[n.en % _colores.length],
                    inclinada: i.isEven,
                    de: n.de == yo ? 'Tú' : nombreDe(n.de),
                    onQuitar: () => onQuitar(n.id),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonalIcon(
              key: const Key('refri-escribir'),
              onPressed: () => _escribir(context),
              icon: const Doodle(Icons.edit),
              label: const Text('Pegar una notita'),
            ),
          ),
        ],
      ),
    );
  }
}

class _Notita extends StatelessWidget {
  const _Notita({
    required this.notita,
    required this.color,
    required this.inclinada,
    required this.de,
    required this.onQuitar,
  });

  final NotitaRefri notita;
  final Color color;
  final bool inclinada;
  final String de;
  final VoidCallback onQuitar;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: inclinada ? -0.03 : 0.03,
      child: Container(
        width: 140,
        padding: const EdgeInsets.fromLTRB(10, 6, 4, 8),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(4),
          boxShadow: const [
            BoxShadow(
              color: Color(0x22000000),
              blurRadius: 3,
              offset: Offset(1, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // El imancito.
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: AppTheme.azul,
                    shape: BoxShape.circle,
                  ),
                ),
                const Spacer(),
                InkWell(
                  onTap: onQuitar,
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Doodle(Icons.close, size: 14, color: AppTheme.gris),
                  ),
                ),
              ],
            ),
            Text(
              notita.texto,
              style: TextStyle(
                fontFamily: AppTheme.manuscrita,
                fontSize: 17,
                color: AppTheme.azul,
                height: 1.1,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '— $de',
              style: const TextStyle(color: AppTheme.gris, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ mascotas
/// Darles de comer a los pececitos o al pajarito (una vez al día).
class MascotaCard extends StatelessWidget {
  const MascotaCard({
    super.key,
    required this.mascota,
    required this.cosa,
    required this.comidita,
    required this.hoy,
    required this.yo,
    required this.nombreDe,
    required this.ocupado,
    required this.onDarDeComer,
  });

  final Mascota mascota;

  /// La pecera o el pajarito que tienen puesto.
  final Cosa cosa;
  final Comidita comidita;
  final DateTime hoy;
  final String yo;
  final String Function(String uid) nombreDe;
  final bool ocupado;
  final VoidCallback onDarDeComer;

  @override
  Widget build(BuildContext context) {
    final comio = comidita.comioHoy(hoy);
    final fuiYo = comidita.por == yo;
    final quien = nombreDe(comidita.por ?? '');
    final pajarito = mascota == Mascota.pajarito;
    final estado = comio
        ? (pajarito
              ? 'Hoy ya comió: ${fuiYo ? 'le diste tú' : 'le dio $quien'}. ¡Está cantando!'
              : 'Hoy ya comieron: ${fuiYo ? 'les diste tú' : 'les dio $quien'}. ¡Están felices!')
        : (pajarito
              ? 'Todavía no come hoy. Tiene hambre.'
              : 'Todavía no comen hoy. Tienen hambre.');
    final faltan = comidita.faltan;
    final nivel = mascota.niveles[comidita.nivel];
    return _tarjeta(
      key: Key('mascota-${mascota.name}'),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            height: 64,
            child: RecorteCasita(capas: [cosa.asset], zona: cosa.lugar!.zona),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nivel, style: _titulo),
                const SizedBox(height: 2),
                Text(
                  estado,
                  style: const TextStyle(color: AppTheme.gris, fontSize: 13),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    if (comidita.racha > 1) '${comidita.racha} días seguidos',
                    if (faltan != null)
                      '${faltan == 1 ? 'falta 1 día' : 'faltan $faltan días'} '
                          'para que ${pajarito ? 'cante mejor' : 'crezca'}',
                  ].join(' · '),
                  style: const TextStyle(color: AppTheme.gris, fontSize: 12),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  key: Key('dar-de-comer-${mascota.name}'),
                  onPressed: ocupado || comio ? null : onDarDeComer,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  child: Text(comio ? 'Ya comió hoy' : 'Darle de comer'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ juguetes
/// Los juguetes que se pueden usar y qué pasa al jugar con cada uno.
const juguetesQueSeUsan = {
  'ratoncitos': '¡El naranja persigue a los ratoncitos!',
  'cubos': '¡Arman una torre de cubitos y la tiran!',
  'patito_hule': '¡Hacen sonar al patito: cuac, cuac!',
  'balde_juguetes': '¡Juegan con el barquito en el agua!',
  'movil_estrellas': '¡Le dan patitas al móvil de estrellas!',
  'globo_aerostatico': '¡Intentan alcanzar el globo!',
  'rascador_torre': '¡Trepan hasta arriba de la torre!',
  'tobogan': '¡Se tiran por el tobogán!',
  'piscina_pelotas': '¡Se esconden en la piscina de pelotas!',
  'tipi': '¡Juegan a las escondidas en la carpita!',
  'piano': '¡Caminan por las teclas del piano!',
  'bateria': '¡Tocan la batería con la colita!',
  'arpa': '¡Hacen sonar las cuerdas del arpa!',
  'estante_peluches': '¡Abrazan a los peluches!',
  'telescopio': '¡Miran las estrellas por el telescopio!',
  'telescopio_dorado': '¡Miran la luna por el telescopio dorado!',
};

/// Los juguetes de [cuarto] que tienen puestos (para el botón de jugar).
List<Cosa> juguetesEn(EstadoCasita estado, Cuarto cuarto) => [
  for (final l in cuarto.lugares)
    if (estado.puesto(l) case final c? when juguetesQueSeUsan.containsKey(c.id))
      c,
];

// ------------------------------------------------------------------ repisa
/// La repisa de premios y las colecciones (con Firebase).
class RepisaScreen extends StatelessWidget {
  const RepisaScreen({
    super.key,
    required this.coupleId,
    required this.uid,
    this.inicioPareja,
  });

  final String coupleId;
  final String uid;
  final DateTime? inicioPareja;

  @override
  Widget build(BuildContext context) {
    final servicio = PescaditosService.instance;
    return StreamBuilder<EstadoCasita>(
      stream: servicio.watch(coupleId),
      builder: (context, estado) => StreamBuilder<Set<Coleccion>>(
        stream: servicio.coleccionesCobradas(coupleId),
        builder: (context, cobradas) => RepisaView(
          estado: estado.data ?? EstadoCasita.vacio,
          cobradas: cobradas.data ?? const {},
          inicioPareja: inicioPareja,
          onCobrar: (c) => servicio.cobrarColeccion(coupleId, uid, c),
        ),
      ),
    );
  }
}

/// La repisa sin Firebase (para probarla y para las capturas).
class RepisaView extends StatefulWidget {
  const RepisaView({
    super.key,
    required this.estado,
    required this.cobradas,
    required this.onCobrar,
    this.inicioPareja,
    this.hoy,
  });

  final EstadoCasita estado;
  final Set<Coleccion> cobradas;
  final Future<int> Function(Coleccion c) onCobrar;
  final DateTime? inicioPareja;
  final DateTime? hoy;

  @override
  State<RepisaView> createState() => _RepisaViewState();
}

class _RepisaViewState extends State<RepisaView> {
  Coleccion? _cobrando;

  Future<void> _cobrar(Coleccion c) async {
    setState(() => _cobrando = c);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final n = await widget.onCobrar(c);
      messenger.showSnackBar(
        SnackBar(
          content: TextoDoodle(
            n > 0
                ? '¡Completaron «${c.nombre}»! +$n 🐟'
                : 'Ya habían cobrado esta colección.',
          ),
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No se pudo cobrar. Prueba otra vez.')),
      );
    } finally {
      if (mounted) setState(() => _cobrando = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.estado;
    final hoy = widget.hoy ?? DateTime.now();
    final inicio = widget.inicioPareja;
    final dias = inicio == null
        ? null
        : DateTime(hoy.year, hoy.month, hoy.day)
                  .difference(DateTime(inicio.year, inicio.month, inicio.day))
                  .inDays +
              1;
    final premios = Premio.de(e, diasJuntos: dias);
    final ganados = premios.where((p) => p.ganado).length;
    return Scaffold(
      backgroundColor: AppTheme.crema,
      appBar: AppBar(
        title: const Text(
          'Premios y colecciones',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text('Nuestra repisa', style: _titulo.copyWith(fontSize: 18)),
          const SizedBox(height: 2),
          Text(
            'Se ganan con lo que hacen juntos, no se compran. '
            'Llevan $ganados de ${premios.length}.',
            style: const TextStyle(color: AppTheme.gris, fontSize: 13),
          ),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 0.78,
            children: [for (final p in premios) _PremioTile(premio: p)],
          ),
          const SizedBox(height: 22),
          Text('Colecciones', style: _titulo.copyWith(fontSize: 18)),
          const SizedBox(height: 2),
          const TextoDoodle(
            'Junten todas las cosas de un grupo y ganan '
            '${Coleccion.premio} 🐟 (una vez por colección).',
            style: TextStyle(color: AppTheme.gris, fontSize: 13),
          ),
          const SizedBox(height: 10),
          for (final c in Coleccion.values) ...[
            _ColeccionTile(
              coleccion: c,
              tenemos: e.tenemos,
              cobrada: widget.cobradas.contains(c),
              cobrando: _cobrando == c,
              onCobrar: () => _cobrar(c),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _PremioTile extends StatelessWidget {
  const _PremioTile({required this.premio});

  final Premio premio;

  @override
  Widget build(BuildContext context) {
    final p = premio;
    return Container(
      key: Key('premio-${p.id}'),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: p.ganado ? const Color(0xFFFFF6D8) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: p.ganado ? AppTheme.amarillo : const Color(0xFFE6E0D6),
          width: 2,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Opacity(
            opacity: p.ganado ? 1 : 0.3,
            child: const Doodle(Icons.emoji_events_outlined, size: 34),
          ),
          const SizedBox(height: 4),
          Text(
            p.nombre,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: TextStyle(
              color: AppTheme.azul,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            p.ganado
                ? '¡Lo ganaron!'
                : '${p.tienen.clamp(0, p.meta)}/${p.meta}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppTheme.gris, fontSize: 11),
          ),
          if (!p.ganado)
            Text(
              p.como,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppTheme.gris, fontSize: 10),
            ),
        ],
      ),
    );
  }
}

class _ColeccionTile extends StatelessWidget {
  const _ColeccionTile({
    required this.coleccion,
    required this.tenemos,
    required this.cobrada,
    required this.cobrando,
    required this.onCobrar,
  });

  final Coleccion coleccion;
  final Set<String> tenemos;
  final bool cobrada;
  final bool cobrando;
  final VoidCallback onCobrar;

  @override
  Widget build(BuildContext context) {
    final c = coleccion;
    final tienen = c.cuantasTienen(tenemos);
    final completa = c.completa(tenemos);
    return _tarjeta(
      key: Key('coleccion-${c.name}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(c.nombre, style: _titulo)),
              Text(
                '$tienen/${c.cosas.length}',
                style: const TextStyle(color: AppTheme.gris, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: tienen / c.cosas.length,
              minHeight: 6,
              color: AppTheme.amarillo,
              backgroundColor: const Color(0xFFEDE7DD),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            [
              for (final id in c.cosas)
                '${tenemos.contains(id) ? '✓' : '·'} '
                    '${Catalogo.porId(id)?.nombre ?? id}',
            ].join('   '),
            style: const TextStyle(color: AppTheme.gris, fontSize: 12),
          ),
          if (completa) ...[
            const SizedBox(height: 8),
            cobrada
                ? Text(
                    '¡Completa! Ya cobraron sus ${Coleccion.premio} pescaditos.',
                    style: TextStyle(
                      color: AppTheme.azul,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  )
                : FilledButton(
                    key: Key('cobrar-${c.name}'),
                    onPressed: cobrando ? null : onCobrar,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 38),
                    ),
                    child: TextoDoodle('Cobrar ${Coleccion.premio} 🐟'),
                  ),
          ],
        ],
      ),
    );
  }
}
