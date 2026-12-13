import 'package:material_ui/material_ui.dart';

import '../../models/app_user.dart';
import '../../services/album_service.dart';
import '../../services/foto_pixelada.dart';
import '../../theme.dart';
import '../../widgets/elegir_imagen.dart';

/// El álbum de fotos de la pared de la casita, con Firebase.
class AlbumScreen extends StatelessWidget {
  const AlbumScreen({
    super.key,
    required this.coupleId,
    required this.me,
    required this.partner,
    required this.onPortada,
  });

  final String coupleId;
  final AppUser me;
  final AppUser? partner;

  /// Pone una foto en el cuadro de la sala.
  final Future<void> Function(String jpg) onPortada;

  @override
  Widget build(BuildContext context) {
    final servicio = AlbumService.instance;
    return StreamBuilder<List<FotoAlbum>>(
      stream: servicio.watch(coupleId),
      builder: (context, snap) => AlbumView(
        fotos: snap.data,
        yo: me.uid,
        pareja: partner?.name,
        onAgregar: (jpg, pie) => servicio.agregar(coupleId, me.uid, jpg, pie),
        onPie: (f, pie) => servicio.cambiarPie(coupleId, f.id, pie),
        onBorrar: (f) => servicio.borrar(coupleId, f.id),
        onPortada: (f) => onPortada(f.jpg),
      ),
    );
  }
}

/// El álbum sin Firebase (para las pruebas y las capturas).
class AlbumView extends StatefulWidget {
  const AlbumView({
    super.key,
    required this.fotos,
    required this.yo,
    required this.onAgregar,
    required this.onPie,
    required this.onBorrar,
    required this.onPortada,
    this.pareja,
    this.elegirFoto,
  });

  /// Null mientras carga.
  final List<FotoAlbum>? fotos;
  final String yo;
  final String? pareja;
  final Future<void> Function(String jpg, String pie) onAgregar;
  final Future<void> Function(FotoAlbum foto, String pie) onPie;
  final Future<void> Function(FotoAlbum foto) onBorrar;
  final Future<void> Function(FotoAlbum foto) onPortada;

  /// Para las pruebas: devuelve el JPG listo en vez de abrir la galería.
  final Future<String?> Function()? elegirFoto;

  @override
  State<AlbumView> createState() => _AlbumViewState();
}

class _AlbumViewState extends State<AlbumView> {
  bool _ocupado = false;

  void _aviso(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(texto)));
  }

  Future<String?> _elegir() async {
    if (widget.elegirFoto case final elegir?) return elegir();
    final bytes = await ElegirImagen.elegir(
      context,
      maxLado: 1200,
      calidad: 90,
    );
    if (bytes == null) return null;
    final jpg = fotoParaCuadro(bytes);
    if (jpg == null) throw StateError('No se pudo leer la foto');
    return jpg;
  }

  Future<void> _agregar() async {
    try {
      final jpg = await _elegir();
      if (jpg == null || !mounted) return;
      final pie = await _pedirPie(context, '');
      if (pie == null || !mounted) return;
      setState(() => _ocupado = true);
      await widget.onAgregar(jpg, pie);
      _aviso('¡Listo! La foto ya está en el álbum.');
    } catch (_) {
      _aviso('No se pudo poner la foto. Prueba con otra.');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _abrir(FotoAlbum f) async {
    final que = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: AspectRatio(
                      aspectRatio: 7 / 6,
                      child: Image.memory(f.bytes, fit: BoxFit.cover),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              if (f.pie.isNotEmpty)
                Text(
                  f.pie,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppTheme.manuscrita,
                    fontSize: 22,
                    color: AppTheme.azul,
                  ),
                ),
              Text(
                _quienCuando(f),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.gris, fontSize: 13),
              ),
              const SizedBox(height: 14),
              FilledButton(
                key: const Key('album-portada'),
                onPressed: () => Navigator.pop(context, 'portada'),
                child: const Text('Poner en el cuadro de la sala'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.pop(context, 'pie'),
                child: const Text('Cambiar lo que dice'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, 'borrar'),
                child: const Text('Quitar del álbum'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || que == null) return;
    try {
      switch (que) {
        case 'portada':
          await widget.onPortada(f);
          _aviso('¡Listo! Esa foto ya está en el cuadro de la sala.');
        case 'pie':
          final pie = await _pedirPie(context, f.pie);
          if (pie != null) await widget.onPie(f, pie);
        case 'borrar':
          if (await _confirmarBorrar() ?? false) {
            await widget.onBorrar(f);
            _aviso('Quitaste la foto del álbum.');
          }
      }
    } catch (_) {
      _aviso('No se pudo guardar. Prueba otra vez.');
    }
  }

  Future<bool?> _confirmarBorrar() => showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('¿Quitar esta foto del álbum?'),
      content: const Text('Se borra para los dos.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('No'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Quitar'),
        ),
      ],
    ),
  );

  String _quienCuando(FotoAlbum f) {
    final quien = f.de == widget.yo
        ? 'La pusiste tú'
        : 'La puso ${widget.pareja ?? 'tu pareja'}';
    final en = f.en;
    if (en == null) return quien;
    const meses = [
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
    return '$quien el ${en.day} ${meses[en.month - 1]} ${en.year}';
  }

  @override
  Widget build(BuildContext context) {
    final fotos = widget.fotos;
    final lleno = (fotos?.length ?? 0) >= FotoAlbum.maximo;
    return Scaffold(
      backgroundColor: AppTheme.crema,
      appBar: AppBar(
        title: const Text(
          'Nuestro álbum',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      floatingActionButton: fotos == null
          ? null
          : FloatingActionButton.extended(
              onPressed: _ocupado || lleno ? null : _agregar,
              backgroundColor: lleno ? AppTheme.gris : AppTheme.azul,
              foregroundColor: AppTheme.crema,
              icon: _ocupado
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppTheme.crema,
                      ),
                    )
                  : const Icon(Icons.add),
              label: Text(lleno ? 'El álbum está lleno' : 'Agregar foto'),
            ),
      body: switch (fotos) {
        null => const Center(child: CircularProgressIndicator()),
        [] => const Padding(
          padding: EdgeInsets.all(32),
          child: Center(
            child: Text(
              'Todavía no hay fotos. Pongan las que más les gustan: se ven '
              'nítidas y una la pueden poner en el cuadro de la sala.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.gris, fontSize: 15),
            ),
          ),
        ),
        final fotos => GridView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 18,
            crossAxisSpacing: 14,
            childAspectRatio: 0.82,
          ),
          itemCount: fotos.length,
          itemBuilder: (context, i) => _Polaroid(
            key: Key('album-foto-$i'),
            foto: fotos[i],
            // Un poquito chuecas, como pegadas a mano.
            giro: (i.isEven ? -1 : 1) * (0.02 + 0.015 * (i % 3)),
            onTap: () => _abrir(fotos[i]),
          ),
        ),
      },
    );
  }
}

/// Una foto con su marco blanco y lo que dice abajo.
class _Polaroid extends StatelessWidget {
  const _Polaroid({
    super.key,
    required this.foto,
    required this.giro,
    required this.onTap,
  });

  final FotoAlbum foto;
  final double giro;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: giro,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(4),
          boxShadow: const [
            BoxShadow(
              color: Color(0x22000000),
              blurRadius: 6,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 7 / 6,
              child: Image.memory(
                foto.bytes,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) =>
                    const ColoredBox(color: Color(0xFFEDE6DC)),
              ),
            ),
            Expanded(
              child: Center(
                child: Text(
                  foto.pie,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppTheme.manuscrita,
                    fontSize: 17,
                    height: 1.05,
                    color: AppTheme.azul,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Pide lo que va debajo de la foto (puede quedar vacío). Null si cancela.
Future<String?> _pedirPie(BuildContext context, String antes) {
  final control = TextEditingController(text: antes);
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('¿Qué dice debajo?'),
      content: TextField(
        key: const Key('album-pie'),
        controller: control,
        autofocus: true,
        maxLength: FotoAlbum.maxPie,
        decoration: const InputDecoration(
          hintText: 'Nuestro primer viaje (puedes dejarlo vacío)',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const Key('album-guardar'),
          onPressed: () => Navigator.pop(context, control.text.trim()),
          child: const Text('Guardar'),
        ),
      ],
    ),
  );
}
