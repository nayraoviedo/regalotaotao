import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../models/app_user.dart';
import '../../models/couple.dart';
import '../../services/dibujo_service.dart';
import '../../theme.dart';
import '../../widgets/doodle.dart';
import '../../services/juegos_extras_service.dart';
import '../../services/juntos_service.dart';
import '../../services/mas_juegos_service.dart';
import '../../services/palabra_service.dart';
import '../../services/pescaditos_service.dart';
import 'dibujo_screen.dart';
import 'album_telefono_screen.dart';
import 'fotos_juegos_screen.dart';
import 'memorama_screen.dart';
import 'palabra_screen.dart';
import 'verdades_screen.dart';
import 'cuatro_screen.dart';
import 'escondidas_screen.dart';
import 'rapido_screen.dart';
import 'records_screen.dart';
import 'rompecabezas_screen.dart';
import 'telefono_screen.dart';
import 'sudoku_screen.dart';

/// "Juegos juntos": juegos para pasar el rato (aparte de los juegos de
/// preguntas). Completar cualquiera da pescaditos.
class JuegosJuntosScreen extends StatelessWidget {
  const JuegosJuntosScreen({
    super.key,
    required this.me,
    required this.couple,
    this.partner,
  });

  final AppUser me;
  final Couple couple;
  final AppUser? partner;

  @override
  Widget build(BuildContext context) {
    final partnerName = partner?.name ?? 'Tu pareja';
    void abrir(Widget w) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    final svc = JuntosService.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('Juegos juntos')),
      body: StreamBuilder<Ronda?>(
        stream: DibujoService.instance.watchActual(couple.id),
        builder: (context, d) => StreamBuilder<Memorama?>(
          stream: svc.watchMemorama(couple.id),
          builder: (context, m) => StreamBuilder<Rompecabezas?>(
            stream: svc.watchRompecabezas(couple.id),
            builder: (context, r) => StreamBuilder<Telefono?>(
              stream: svc.watchTelefono(couple.id),
              builder: (context, t) => StreamBuilder<RachaJuegos?>(
                stream: JuegosExtrasService.instance.watchRacha(couple.id),
                builder: (context, ra) => StreamBuilder<PalabraDelDia?>(
                  stream: PalabraService.instance.watchHoy(couple.id),
                  builder: (context, pa) => StreamBuilder<List<Verdades>>(
                    stream: PalabraService.instance.watchVerdades(couple.id),
                    builder: (context, ve) => StreamBuilder<List<Rapido>>(
                      stream: MasJuegosService.instance.watchRapido(couple.id),
                      builder: (context, ra2) => StreamBuilder<List<Cuatro>>(
                        stream: MasJuegosService.instance.watchCuatro(
                          couple.id,
                        ),
                        builder: (context, cu) =>
                            StreamBuilder<List<Escondidas>>(
                              stream: MasJuegosService.instance.watchEscondidas(
                                couple.id,
                              ),
                              builder: (context, es) => JuegosJuntosVista(
                                rapido: ra2.data?.firstOrNull,
                                cuatro: cu.data?.firstOrNull,
                                escondidas: es.data?.firstOrNull,
                                onRapido: () => abrir(
                                  RapidoScreen(
                                    me: me,
                                    couple: couple,
                                    partner: partner,
                                  ),
                                ),
                                onCuatro: () => abrir(
                                  CuatroScreen(
                                    me: me,
                                    couple: couple,
                                    partner: partner,
                                  ),
                                ),
                                onEscondidas: () => abrir(
                                  EscondidasScreen(
                                    me: me,
                                    couple: couple,
                                    partner: partner,
                                  ),
                                ),
                                palabra: pa.data,
                                verdades: ve.data?.firstOrNull,
                                partnerUid: partner?.uid,
                                onPalabra: () => abrir(
                                  PalabraScreen(
                                    me: me,
                                    couple: couple,
                                    partner: partner,
                                  ),
                                ),
                                onVerdades: () => abrir(
                                  VerdadesScreen(
                                    me: me,
                                    couple: couple,
                                    partner: partner,
                                  ),
                                ),
                                racha: RachaJuegos.vigente(
                                  ra.data,
                                  PescaditosService.dia(),
                                  JuegosExtrasService.ayer(),
                                ),
                                onRecords: () => abrir(
                                  RecordsScreen(
                                    me: me,
                                    couple: couple,
                                    partner: partner,
                                  ),
                                ),
                                onAlbum: () => abrir(
                                  AlbumTelefonoScreen(
                                    coupleId: couple.id,
                                    uid: me.uid,
                                    partnerName: partnerName,
                                  ),
                                ),
                                uid: me.uid,
                                partnerName: partnerName,
                                ronda: d.data,
                                memorama: m.data,
                                rompecabezas: r.data,
                                telefono: t.data,
                                onDibujo: () => abrir(
                                  DibujoScreen(
                                    me: me,
                                    couple: couple,
                                    partner: partner,
                                  ),
                                ),
                                onTelefono: () => abrir(
                                  TelefonoScreen(
                                    me: me,
                                    couple: couple,
                                    partner: partner,
                                  ),
                                ),
                                onMemorama: () => abrir(
                                  MemoramaScreen(
                                    me: me,
                                    couple: couple,
                                    partner: partner,
                                  ),
                                ),
                                onRompecabezas: () => abrir(
                                  RompecabezasScreen(
                                    me: me,
                                    couple: couple,
                                    partner: partner,
                                  ),
                                ),
                                onSudoku: () => abrir(
                                  SudokuScreen(
                                    coupleId: couple.id,
                                    uid: me.uid,
                                    partnerName: partnerName,
                                  ),
                                ),
                                onFotos: () => abrir(
                                  FotosJuegosScreen(
                                    coupleId: couple.id,
                                    uid: me.uid,
                                    partnerName: partnerName,
                                  ),
                                ),
                              ),
                            ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// La lista de juegos sin Firebase.
class JuegosJuntosVista extends StatelessWidget {
  const JuegosJuntosVista({
    super.key,
    required this.uid,
    required this.partnerName,
    required this.onDibujo,
    required this.onTelefono,
    required this.onMemorama,
    required this.onRompecabezas,
    required this.onSudoku,
    required this.onFotos,
    this.onRecords,
    this.onAlbum,
    this.onPalabra,
    this.onVerdades,
    this.onRapido,
    this.onCuatro,
    this.onEscondidas,
    this.rapido,
    this.cuatro,
    this.escondidas,
    this.palabra,
    this.verdades,
    this.partnerUid,
    this.racha = 0,
    this.ronda,
    this.memorama,
    this.rompecabezas,
    this.telefono,
  });

  final String uid;
  final String partnerName;
  final Ronda? ronda;
  final Memorama? memorama;
  final Rompecabezas? rompecabezas;
  final Telefono? telefono;
  final VoidCallback onDibujo;
  final VoidCallback onTelefono;
  final VoidCallback onMemorama;
  final VoidCallback onRompecabezas;
  final VoidCallback onSudoku;
  final VoidCallback onFotos;
  final VoidCallback? onRecords;
  final VoidCallback? onAlbum;

  /// La palabra del día y "Dos verdades y una mentira" (la última).
  final VoidCallback? onPalabra;
  final VoidCallback? onVerdades;
  final PalabraDelDia? palabra;
  final Verdades? verdades;
  final String? partnerUid;

  /// Responde rápido, Cuatro en línea y Escondidas (la última partida).
  final VoidCallback? onRapido;
  final VoidCallback? onCuatro;
  final VoidCallback? onEscondidas;
  final Rapido? rapido;
  final Cuatro? cuatro;
  final Escondidas? escondidas;

  /// Días seguidos que llevan terminando un juego juntos.
  final int racha;

  Widget _tarjetaPalabra(VoidCallback abrir) {
    final p = palabra;
    final yaJugue = p != null && p.termino(uid);
    final otro = partnerUid;
    final otroTermino = p != null && otro != null && p.termino(otro);
    final mios = p?.de(uid).length ?? 0;
    final (String texto, String boton, bool aviso) = switch (p) {
      _ when yaJugue && otroTermino => (
        p.adivino(uid)
            ? 'Hoy la adivinaste en $mios. Entra a comparar con '
                  '$partnerName. Mañana hay otra.'
            : 'Hoy no salió. Entra a ver cómo le fue a $partnerName. '
                  'Mañana hay otra.',
        'Ver tableros',
        false,
      ),
      _ when yaJugue => (
        'Ya jugaste la de hoy. Falta $partnerName: te avisamos cuando '
            'termine.',
        'Ver mi tablero',
        false,
      ),
      _ when otroTermino => (
        '¡$partnerName ya jugó la palabra de hoy! ¿La sacas en menos '
            'intentos?',
        mios > 0 ? 'Seguir' : '¡A jugar!',
        true,
      ),
      _ => (
        'Una palabra secreta de 5 letras, la misma para los dos. Cada uno '
            'tiene 6 intentos. Cada día hay una nueva.',
        mios > 0 ? 'Seguir' : 'Jugar',
        false,
      ),
    };
    return TarjetaJuegoJuntos(
      titulo: 'La palabra del día',
      dibujo: JuegosJuntos.dibujoPalabra,
      descripcion: texto,
      aviso: aviso,
      boton: boton,
      onTap: abrir,
    );
  }

  Widget _tarjetaRapido(VoidCallback abrir) {
    final p = rapido;
    final jugando = p != null && !p.terminada;
    final teToca = jugando && !p.respondio(uid) && p.respuestas.isNotEmpty;
    final esperas = jugando && p.respondio(uid);
    return TarjetaJuegoJuntos(
      titulo: 'Responde rápido',
      dibujo: JuegosJuntos.dibujoRapido,
      descripcion: teToca
          ? '¡$partnerName ya respondió! Te toca: ¿escriben lo mismo?'
          : esperas
          ? 'Ya respondiste. Esperando a $partnerName.'
          : 'Salen 5 categorías y tienen 10 segundos para cada una. '
                'Ganan puntos cuando escriben lo mismo.',
      aviso: teToca,
      boton: teToca ? '¡A jugar!' : (esperas ? 'Ver' : 'Jugar'),
      onTap: abrir,
    );
  }

  Widget _tarjetaCuatro(VoidCallback abrir) {
    final p = cuatro;
    final enJuego = p != null && !p.terminada;
    final teToca = enJuego && p.teToca(uid) && p.jugadas.isNotEmpty;
    final esperas = enJuego && !p.teToca(uid);
    return TarjetaJuegoJuntos(
      titulo: 'Cuatro en línea',
      dibujo: JuegosJuntos.dibujoCuatro,
      descripcion: teToca
          ? '$partnerName ya jugó. ¡Te toca!'
          : esperas
          ? 'Le toca a $partnerName. Te avisamos cuando juegue.'
          : 'Por turnos, cada uno suelta un gatito en una columna. Gana '
                'quien junta cuatro seguidos.',
      aviso: teToca,
      boton: teToca ? '¡Te toca!' : (enJuego ? 'Ver' : 'Jugar'),
      onTap: abrir,
    );
  }

  Widget _tarjetaEscondidas(VoidCallback abrir) {
    final p = escondidas;
    final teToca = p != null && !p.terminada && p.por != uid;
    final esperas = p != null && !p.terminada && p.por == uid;
    return TarjetaJuegoJuntos(
      titulo: 'Escondidas',
      dibujo: JuegosJuntos.dibujoEscondidas,
      descripcion: teToca
          ? '$partnerName escondió a un gatito bebé en la casita. '
                '¡Búscalo!'
          : esperas
          ? 'Esperando que $partnerName busque al gatito bebé.'
          : 'Esconde a un gatito bebé en la casita. $partnerName tiene 3 '
                'intentos para encontrarlo.',
      aviso: teToca,
      boton: teToca ? '¡A buscar!' : (esperas ? 'Ver' : 'Jugar'),
      onTap: abrir,
    );
  }

  Widget _tarjetaVerdades(VoidCallback abrir) {
    final v = verdades;
    final teToca = v != null && !v.terminada && v.de != uid;
    final esperas = v != null && !v.terminada && v.de == uid;
    return TarjetaJuegoJuntos(
      titulo: 'Dos verdades y una mentira',
      dibujo: JuegosJuntos.dibujoVerdades,
      descripcion: teToca
          ? '$partnerName escribió tres cosas sobre sí. ¿Descubres cuál es '
                'la mentira?'
          : esperas
          ? 'Esperando que $partnerName adivine cuál es tu mentira.'
          : 'Escribe tres cosas sobre ti, una de mentira. $partnerName '
                'adivina cuál es. Después le toca a $partnerName.',
      aviso: teToca,
      boton: teToca ? '¡A adivinar!' : (esperas ? 'Ver' : 'Jugar'),
      onTap: abrir,
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = ronda;
    final teEspera = r != null && r.enJuego && !r.dibujo(uid);
    final estasDibujando = r != null && r.enJuego && r.dibujo(uid);
    final m = memorama;
    final mEnJuego = m != null && !m.terminada;
    final rc = rompecabezas;
    final rEnJuego = rc != null && !rc.terminada;
    final tel = telefono;
    final tHechos = tel?.hechos(uid) ?? 0;
    final tOtro = [
      for (final e in tel?.progreso.entries ?? <MapEntry<String, int>>[])
        if (e.key != uid) e.value,
    ].fold(0, math.max);
    final tEnJuego = tel != null && !tel.terminada;
    final tTeToca =
        tEnJuego &&
        tHechos < Telefono.turnos &&
        (tHechos == 0 || tOtro >= tHechos);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      children: [
        const Text(
          'Para jugar un ratito juntos. Terminar cualquier juego les da '
          'pescaditos para la casita.',
          style: TextStyle(color: AppTheme.gris, fontSize: 14.5),
        ),
        const SizedBox(height: 12),
        RachaJuegosVista(dias: racha),
        const SizedBox(height: 16),
        if (onPalabra case final abrir?) ...[
          _tarjetaPalabra(abrir),
          const SizedBox(height: 14),
        ],
        if (onVerdades case final abrir?) ...[
          _tarjetaVerdades(abrir),
          const SizedBox(height: 14),
        ],
        if (onRapido case final abrir?) ...[
          _tarjetaRapido(abrir),
          const SizedBox(height: 14),
        ],
        if (onCuatro case final abrir?) ...[
          _tarjetaCuatro(abrir),
          const SizedBox(height: 14),
        ],
        if (onEscondidas case final abrir?) ...[
          _tarjetaEscondidas(abrir),
          const SizedBox(height: 14),
        ],
        TarjetaJuegoJuntos(
          titulo: 'Dibuja y adivina',
          dibujo: Dibujos.dibujoJuego,
          descripcion: teEspera
              ? '¡$partnerName está dibujando algo para ti! Entra a adivinar.'
              : estasDibujando
              ? 'Estás dibujando "${r.palabra}". Sigue tu dibujo.'
              : 'Uno dibuja y $partnerName lo ve en vivo y adivina por el '
                    'chat. Al adivinar, cambian los turnos.',
          aviso: teEspera,
          boton: teEspera
              ? '¡A adivinar!'
              : estasDibujando
              ? 'Seguir dibujando'
              : 'Jugar',
          onTap: onDibujo,
        ),
        const SizedBox(height: 14),
        TarjetaJuegoJuntos(
          titulo: 'Teléfono descompuesto',
          dibujo: JuegosJuntos.dibujoTelefono,
          descripcion: tTeToca
              ? '¡Te toca! Vas en el turno ${tHechos + 1} de '
                    '${Telefono.turnos}.'
              : tEnJuego && tHechos >= Telefono.turnos
              ? 'Ya hiciste tu parte. Cuando $partnerName termine, verán '
                    'cómo cambiaron sus frases.'
              : tEnJuego
              ? 'Le toca a $partnerName. Te avisamos cuando sea tu turno.'
              : 'Escriban una frase secreta y dibújenla; el otro adivina, '
                    'y así. Al final ven cuánto cambió.',
          aviso: tTeToca,
          boton: tTeToca ? '¡Te toca!' : (tEnJuego ? 'Ver partida' : 'Jugar'),
          onTap: onTelefono,
        ),
        const SizedBox(height: 14),
        TarjetaJuegoJuntos(
          titulo: 'Memorama',
          dibujo: JuegosJuntos.dibujoMemorama,
          descripcion: mEnJuego
              ? (m.turno == uid
                    ? '¡Te toca! Van ${m.puntos(uid)} a '
                          '${m.parejas.length ~/ 2 - m.puntos(uid)}.'
                    : 'Le toca a $partnerName. Van ${m.puntos(uid)} a '
                          '${m.parejas.length ~/ 2 - m.puntos(uid)}.')
              : 'Encuentren las parejas por turnos. Las cartas son sus '
                    'fotos.',
          aviso: mEnJuego && m.turno == uid,
          boton: mEnJuego
              ? (m.turno == uid ? '¡Te toca!' : 'Ver partida')
              : 'Jugar',
          onTap: onMemorama,
        ),
        const SizedBox(height: 14),
        TarjetaJuegoJuntos(
          titulo: 'Rompecabezas para 2',
          dibujo: JuegosJuntos.dibujoRompecabezas,
          descripcion: rEnJuego
              ? (rc.turno == uid
                    ? '¡Te toca mover una pieza! Llevan ${rc.enSuLugar} de '
                          '${rc.orden.length}.'
                    : 'Le toca a $partnerName. Llevan ${rc.enSuLugar} de '
                          '${rc.orden.length}.')
              : 'Armen una foto de ustedes entre los dos, una pieza por '
                    'turno.',
          aviso: rEnJuego && rc.turno == uid,
          boton: rEnJuego
              ? (rc.turno == uid ? '¡Te toca!' : 'Ver rompecabezas')
              : 'Jugar',
          onTap: onRompecabezas,
        ),
        const SizedBox(height: 14),
        TarjetaJuegoJuntos(
          titulo: 'Sudoku',
          dibujo: JuegosJuntos.dibujoSudoku,
          descripcion:
              'En pareja (un tablero para los dos, en vivo) o a solas un '
              'ratito. Completarlo también da pescaditos.',
          boton: 'Jugar',
          onTap: onSudoku,
        ),
        const SizedBox(height: 12),
        TextButton.icon(
          onPressed: onFotos,
          icon: Doodle(
            Icons.photo_library_outlined,
            color: AppTheme.azul,
            size: 22,
          ),
          label: const Text('Nuestras fotos para jugar'),
        ),
        if (onRecords != null)
          TextButton.icon(
            onPressed: onRecords,
            icon: Doodle(
              Icons.emoji_events_outlined,
              color: AppTheme.azul,
              size: 22,
            ),
            label: const Text('Récords'),
          ),
        if (onAlbum != null)
          TextButton.icon(
            onPressed: onAlbum,
            icon: Doodle(
              Icons.auto_stories_outlined,
              color: AppTheme.azul,
              size: 22,
            ),
            label: const Text('Álbum de frases del teléfono'),
          ),
      ],
    );
  }
}

/// Cuántos días seguidos llevan jugando juntos y el siguiente premio.
class RachaJuegosVista extends StatelessWidget {
  const RachaJuegosVista({super.key, required this.dias});
  final int dias;

  @override
  Widget build(BuildContext context) {
    final p = RachaJuegos.proximo(dias);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: dias > 0 ? AppTheme.azul : Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Doodle(
            Icons.local_fire_department_rounded,
            color: dias > 0 ? AppTheme.amarillo : AppTheme.gris,
            size: 30,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dias == 0
                      ? 'Empiecen una racha de juegos'
                      : dias == 1
                      ? '1 día jugando juntos'
                      : '$dias días seguidos jugando juntos',
                  style: TextStyle(
                    color: dias > 0 ? AppTheme.amarillo : AppTheme.azul,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  p == null
                      ? '¡Ya ganaron todos los premios de racha!'
                      : dias == 0
                      ? 'Terminen un juego juntos cada día. A los ${p.$1} '
                            'días ganan ${p.$2} pescaditos extra.'
                      : p.$1 - dias == 1
                      ? 'Falta 1 día para ganar ${p.$2} pescaditos extra.'
                      : 'Faltan ${p.$1 - dias} días para ganar ${p.$2} '
                            'pescaditos extra.',
                  style: TextStyle(
                    color: dias > 0 ? AppTheme.crema : AppTheme.gris,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Dibujos de las tarjetas (PNG con fondo transparente, reemplazables).
class JuegosJuntos {
  JuegosJuntos._();
  static const dibujoMemorama = 'assets/images/juego_memorama.png';
  static const dibujoTelefono = 'assets/images/juego_telefono.png';
  static const dibujoRompecabezas = 'assets/images/juego_rompecabezas.png';
  static const dibujoSudoku = 'assets/images/juego_sudoku.png';
  static const dibujoPalabra = 'assets/images/juego_palabra.png';
  static const dibujoVerdades = 'assets/images/juego_verdades.png';
  static const dibujoRapido = 'assets/images/juego_rapido.png';
  static const dibujoCuatro = 'assets/images/juego_cuatro.png';
  static const dibujoEscondidas = 'assets/images/juego_escondidas.png';
}

class TarjetaJuegoJuntos extends StatelessWidget {
  const TarjetaJuegoJuntos({
    super.key,
    required this.titulo,
    required this.dibujo,
    required this.descripcion,
    required this.boton,
    required this.onTap,
    this.aviso = false,
  });

  final String titulo;
  final String dibujo;
  final String descripcion;
  final String boton;
  final VoidCallback onTap;

  /// Te están esperando: la tarjeta se pinta de azul.
  final bool aviso;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      color: aviso ? AppTheme.azul : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 900 / 520,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppTheme.crema,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Image.asset(
                    dibujo,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => Center(
                      child: Doodle(Icons.edit, size: 64, color: AppTheme.azul),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                titulo,
                style: TextStyle(
                  color: aviso ? AppTheme.amarillo : AppTheme.azul,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                descripcion,
                style: TextStyle(
                  color: aviso ? AppTheme.crema : AppTheme.gris,
                  fontSize: 14,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: onTap,
                style: aviso
                    ? FilledButton.styleFrom(
                        backgroundColor: AppTheme.amarillo,
                        foregroundColor: AppTheme.azul,
                      )
                    : null,
                child: Text(boton),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tarjeta del inicio: avisa si tu pareja está dibujando para ti.
class JuntosInicio extends StatelessWidget {
  const JuntosInicio({
    super.key,
    required this.coupleId,
    required this.uid,
    required this.partnerName,
    required this.onTap,
  });

  final String coupleId;
  final String uid;
  final String partnerName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => StreamBuilder<Ronda?>(
    stream: DibujoService.instance.watchActual(coupleId),
    builder: (context, s) => TarjetaJuntos(
      ronda: s.data,
      uid: uid,
      partnerName: partnerName,
      onTap: onTap,
    ),
  );
}

/// La tarjeta del inicio sin Firebase.
class TarjetaJuntos extends StatelessWidget {
  const TarjetaJuntos({
    super.key,
    required this.uid,
    required this.partnerName,
    required this.onTap,
    this.ronda,
  });

  final Ronda? ronda;
  final String uid;
  final String partnerName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final r = ronda;
    // Solo avisa si la ronda es de hoy (una vieja sin terminar no molesta).
    final reciente =
        r?.creadaEn == null ||
        DateTime.now().difference(r!.creadaEn!) < const Duration(hours: 6);
    final aviso = r != null && r.enJuego && !r.dibujo(uid) && reciente;
    return Card(
      margin: EdgeInsets.zero,
      color: aviso ? AppTheme.azul : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              SizedBox(
                width: 84,
                height: 56,
                child: Image.asset(
                  Dibujos.dibujoJuego,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => Doodle(
                    Icons.edit,
                    size: 40,
                    color: aviso ? AppTheme.crema : AppTheme.azul,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Juegos juntos',
                      style: TextStyle(
                        color: aviso ? AppTheme.amarillo : AppTheme.azul,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      aviso
                          ? '¡$partnerName está dibujando para ti! '
                                'Ven a adivinar'
                          : 'Dibuja y adivina, teléfono descompuesto, memorama y más',
                      style: TextStyle(
                        color: aviso ? AppTheme.crema : AppTheme.gris,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              Doodle(
                Icons.chevron_right,
                color: aviso ? AppTheme.crema : AppTheme.gris,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
