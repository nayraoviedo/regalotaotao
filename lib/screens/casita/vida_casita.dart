import 'package:material_ui/material_ui.dart';

import '../../models/note.dart';
import '../../services/pescaditos_service.dart';
import '../notes/tablero/notas_style.dart';
import '../../theme.dart';
import '../../widgets/doodle.dart';
import '../../widgets/texto_doodle.dart';
import 'cuarto.dart';

/// Lo que hace que la casita se sienta viva: las notas en el refri, darles de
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
/// Las notas de los dos (las de la sección Notas), pegadas en el refri de
/// la cocina. Tocar una abre el tablero; también se puede escribir otra.
class RefriCard extends StatelessWidget {
  const RefriCard({
    super.key,
    required this.notas,
    required this.yo,
    required this.nombreDe,
    required this.onVerTodas,
    this.onEscribir,
    this.onCambiarRefri,
    this.enTarjeta = true,
  });

  final List<Note> notas;
  final String yo;
  final String Function(String uid) nombreDe;
  final VoidCallback onVerTodas;
  final VoidCallback? onEscribir;

  /// Para elegir otro refri en la tienda (en la hoja que sale al tocarlo).
  final VoidCallback? onCambiarRefri;

  /// En false se dibuja sin el fondo blanco (dentro de una hoja de abajo).
  final bool enTarjeta;

  /// Cuántas notas se ven en el refri: las más nuevas.
  static const caben = 6;

  @override
  Widget build(BuildContext context) {
    final pegadas = notas.take(caben).toList();
    final contenido = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Notas en el refri', style: _titulo),
        const SizedBox(height: 2),
        Text(
          notas.isEmpty
              ? 'Aquí se pegan las notas de los dos que escriben en Notas.'
              : 'Las notas de los dos, de la sección Notas. Toca una para '
                    'verla.',
          style: const TextStyle(color: AppTheme.gris, fontSize: 13),
        ),
        if (pegadas.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, n) in pegadas.indexed)
                _Notita(
                  key: Key('refri-nota-${n.id}'),
                  nota: n,
                  inclinada: i.isEven,
                  de: n.authorId == yo ? 'Tú' : nombreDe(n.authorId),
                  onTap: onVerTodas,
                ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (onEscribir != null)
              FilledButton.tonalIcon(
                key: const Key('refri-escribir'),
                onPressed: onEscribir,
                icon: const Doodle(Icons.edit),
                label: const Text('Escribir una nota'),
              ),
            if (notas.isNotEmpty)
              OutlinedButton(
                key: const Key('refri-ver-todas'),
                onPressed: onVerTodas,
                child: Text(
                  notas.length > caben
                      ? 'Ver las ${notas.length} notas'
                      : 'Ver en Notas',
                ),
              ),
            if (onCambiarRefri != null)
              TextButton(
                key: const Key('refri-cambiar'),
                onPressed: onCambiarRefri,
                child: const Text('Cambiar el refri'),
              ),
          ],
        ),
      ],
    );
    return enTarjeta
        ? _tarjeta(key: const Key('refri-card'), child: contenido)
        : contenido;
  }
}

/// Lo que se lee de una nota en el refri: el título, o el texto, o los
/// primeros pendientes de una lista.
String textoDeNota(Note n) {
  if (n.title case final t? when t.trim().isNotEmpty) return t.trim();
  if (n.items case final items? when items.isNotEmpty) {
    return items.take(3).map((i) => '• ${i.texto}').join('\n');
  }
  return n.text.trim();
}

class _Notita extends StatelessWidget {
  const _Notita({
    super.key,
    required this.nota,
    required this.inclinada,
    required this.de,
    required this.onTap,
  });

  final Note nota;
  final bool inclinada;
  final String de;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = NotasStyle.color(nota.color);
    return Transform.rotate(
      angle: inclinada ? -0.03 : 0.03,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 140,
          padding: const EdgeInsets.fromLTRB(10, 6, 8, 8),
          decoration: BoxDecoration(
            color: color.relleno,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: color.borde, width: 1),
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
              // El imancito.
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: AppTheme.azul,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                textoDeNota(nota),
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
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
