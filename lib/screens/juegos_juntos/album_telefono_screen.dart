import 'package:material_ui/material_ui.dart';

import '../../services/juegos_extras_service.dart';
import '../../services/juntos_service.dart';
import '../../theme.dart';
import '../../widgets/doodle.dart';
import 'telefono_screen.dart' show RevelacionPartida;

/// Álbum del teléfono descompuesto: las partidas terminadas, con sus
/// favoritas aparte para volver a reírse.
class AlbumTelefonoScreen extends StatefulWidget {
  const AlbumTelefonoScreen({
    super.key,
    required this.coupleId,
    required this.uid,
    required this.partnerName,
  });

  final String coupleId;
  final String uid;
  final String partnerName;

  @override
  State<AlbumTelefonoScreen> createState() => _AlbumTelefonoScreenState();
}

class _AlbumTelefonoScreenState extends State<AlbumTelefonoScreen> {
  late final _album = JuegosExtrasService.instance.watchAlbum(widget.coupleId);
  bool _soloFavoritas = false;

  /// Primera y última frase de tu cadena, y los retos de la v3.
  final _resumenes = <String, Future<(String?, String?, List<String>)>>{};

  Future<(String?, String?, List<String>)> _resumenDe(
    Telefono t,
  ) => _resumenes[t.id] ??= () async {
    final svc = JuntosService.instance;
    if (t.version > Telefono.versionActual) {
      return ('Actualiza la app', 'para ver esta partida', const <String>[]);
    }
    if (t.version >= 3) {
      final pasos = await svc.pasos(widget.coupleId, t.id, version: t.version);
      String? inicio;
      String? fin;
      final retos = <String>[];
      for (final p in pasos) {
        if (p.cadena == widget.uid) {
          if (p.paso == 0) inicio = p.frase;
          if (p.paso == 3) fin = p.texto;
        }
        final r = p.retoDibujo;
        if (r != null && r != RetoDibujo.ninguna && !retos.contains(r.nombre)) {
          retos.add(r.nombre);
        }
      }
      return (inicio, fin, retos);
    }
    final inicio = await svc.paso(
      widget.coupleId,
      t.id,
      widget.uid,
      0,
      version: t.version,
    );
    if (t.version == 2) {
      return (inicio?.texto, 'Mira el dibujo final', const <String>[]);
    }
    final fin = await svc.paso(
      widget.coupleId,
      t.id,
      widget.uid,
      4,
      version: t.version,
    );
    return (inicio?.texto, fin?.texto, const <String>[]);
  }();

  void _abrir(Telefono t) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('Teléfono descompuesto')),
        body: StreamBuilder<List<Telefono>>(
          stream: _album,
          builder: (context, s) => RevelacionPartida(
            coupleId: widget.coupleId,
            telefono:
                [
                  for (final x in s.data ?? const <Telefono>[])
                    if (x.id == t.id) x,
                ].firstOrNull ??
                t,
            uid: widget.uid,
            partnerName: widget.partnerName,
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Álbum de frases')),
    body: StreamBuilder<List<Telefono>>(
      stream: _album,
      builder: (context, s) {
        if (s.hasError) {
          return const Center(child: Text('No se pudo cargar el álbum'));
        }
        if (!s.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final todas = s.data!;
        final lista = _soloFavoritas
            ? [
                for (final t in todas)
                  if (t.favorita) t,
              ]
            : todas;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Todas')),
                ButtonSegment(value: true, label: Text('Favoritas')),
              ],
              selected: {_soloFavoritas},
              showSelectedIcon: false,
              onSelectionChanged: (v) =>
                  setState(() => _soloFavoritas = v.first),
            ),
            const SizedBox(height: 14),
            if (lista.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _soloFavoritas
                      ? 'Todavía no guardan ninguna. Al ver cómo cambiaron '
                            'sus frases, toquen "Guardar en favoritas".'
                      : 'Aquí van a quedar sus partidas cuando terminen '
                            'un teléfono descompuesto.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppTheme.gris),
                ),
              ),
            for (final t in lista)
              FutureBuilder<(String?, String?, List<String>)>(
                future: _resumenDe(t),
                builder: (context, f) => TarjetaAlbum(
                  inicio: f.data?.$1,
                  fin: f.data?.$2,
                  retos: f.data?.$3 ?? const <String>[],
                  fecha: t.creadaEn,
                  favorita: t.favorita,
                  onTap: () => _abrir(t),
                  onFavorita: () => JuegosExtrasService.instance
                      .favorita(widget.coupleId, t.id, !t.favorita)
                      .catchError((_) {}),
                ),
              ),
          ],
        );
      },
    ),
  );
}

/// Una partida del álbum: de qué frase empezó y en qué terminó.
class TarjetaAlbum extends StatelessWidget {
  const TarjetaAlbum({
    super.key,
    required this.inicio,
    required this.fin,
    required this.fecha,
    required this.favorita,
    required this.onTap,
    required this.onFavorita,
    this.retos = const <String>[],
  });

  final String? inicio;
  final String? fin;

  /// Retos de los dibujos de la versión 3.
  final List<String> retos;
  final DateTime? fecha;
  final bool favorita;
  final VoidCallback onTap;
  final VoidCallback onFavorita;

  static const _meses = [
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];

  @override
  Widget build(BuildContext context) {
    final f = fecha;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 6, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (f != null)
                      Text(
                        '${f.day} ${_meses[f.month - 1]}',
                        style: const TextStyle(
                          color: AppTheme.gris,
                          fontSize: 12,
                        ),
                      ),
                    const SizedBox(height: 2),
                    Text(
                      inicio ?? '…',
                      style: TextStyle(
                        color: AppTheme.azul,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Row(
                      children: [
                        const Doodle(
                          Icons.subdirectory_arrow_right_rounded,
                          color: AppTheme.gris,
                          size: 18,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            fin ?? '…',
                            style: const TextStyle(
                              color: AppTheme.gris,
                              fontSize: 14,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (retos.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: [
                            for (final r in retos)
                              Chip(
                                visualDensity: VisualDensity.compact,
                                label: Text(
                                  'Reto: $r',
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: favorita
                    ? 'Quitar de favoritas'
                    : 'Guardar en favoritas',
                onPressed: onFavorita,
                icon: Doodle(
                  favorita ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: favorita ? AppTheme.amarillo : AppTheme.gris,
                  size: 26,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
