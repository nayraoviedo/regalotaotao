import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/dibujo.dart' show Mensaje;
import '../models/juntos.dart';
import '../models/sudoku.dart';
import '../models/telefono.dart';
import 'db.dart';
import 'notify_service.dart';
import 'pescaditos_service.dart';

export '../models/juntos.dart';
export '../models/telefono.dart';

/// Fotos para los juegos, memorama y rompecabezas.
///
/// `couples/{id}/fotosJuegos/{id}`   fotos que suben los dos (JPG chiquito)
/// `couples/{id}/memoramas/{id}`     partidas de memorama
/// `couples/{id}/rompecabezas/{id}`  partidas de rompecabezas
/// `couples/{id}/sudokus/{id}`       sudokus en pareja (un tablero para 2)
class JuntosService {
  JuntosService._();
  static final instance = JuntosService._();

  CollectionReference<Map<String, dynamic>> _fotos(String c) =>
      Db.coupleSub(c, 'fotosJuegos');
  CollectionReference<Map<String, dynamic>> _memoramas(String c) =>
      Db.coupleSub(c, 'memoramas');
  CollectionReference<Map<String, dynamic>> _rompe(String c) =>
      Db.coupleSub(c, 'rompecabezas');
  CollectionReference<Map<String, dynamic>> _sudokus(String c) =>
      Db.coupleSub(c, 'sudokus');

  // ---- Fotos ----

  Stream<List<FotoJuego>> watchFotos(String coupleId) =>
      _fotos(coupleId)
          .orderBy('creadaEn', descending: true)
          .limit(Juntos.maxFotos)
          .snapshots()
          .map((q) => [for (final d in q.docs) ?FotoJuego.fromDoc(d)]);

  Future<List<FotoJuego>> fotos(String coupleId) async {
    final q = await _fotos(coupleId)
        .orderBy('creadaEn', descending: true)
        .limit(Juntos.maxFotos)
        .get();
    return [for (final d in q.docs) ?FotoJuego.fromDoc(d)];
  }

  /// Las fotos ya leídas (cada foto se lee una sola vez por sesión).
  final _cache = <String, Uint8List?>{};

  Future<Uint8List?> bytesDe(String coupleId, String fotoId) async {
    if (_cache.containsKey(fotoId)) return _cache[fotoId];
    final d = FotoJuego.fromDoc(await _fotos(coupleId).doc(fotoId).get());
    final b = d == null ? null : base64Decode(d.jpg);
    _cache[fotoId] = b;
    return b;
  }

  void recordar(FotoJuego f) => _cache[f.id] ??= base64Decode(f.jpg);

  Future<String> subirFoto(String coupleId, String uid, Uint8List jpg) async {
    final ref = _fotos(coupleId).doc();
    await ref.set({
      'por': uid,
      'jpg': base64Encode(jpg),
      'creadaEn': FieldValue.serverTimestamp(),
    });
    _cache[ref.id] = jpg;
    return ref.id;
  }

  Future<void> borrarFoto(String coupleId, String fotoId) =>
      _fotos(coupleId).doc(fotoId).delete();

  // ---- Memorama ----

  Stream<Memorama?> watchMemorama(String coupleId) =>
      _memoramas(coupleId)
          .orderBy('creadaEn', descending: true)
          .limit(1)
          .snapshots()
          .map((q) => q.docs.isEmpty ? null : Memorama.fromDoc(q.docs.first));

  /// Empieza un memorama con las fotos de los dos. Empieza [uid].
  Future<String> empezarMemorama(String coupleId, String uid) async {
    final fs = await fotos(coupleId);
    final ref = _memoramas(coupleId).doc();
    await ref.set({
      'por': uid,
      'cartas': Memorama.barajar([for (final f in fs) f.id]),
      'turno': uid,
      'abiertas': <int>[],
      'parejas': <String, String>{},
      'estado': 'jugando',
      'creadaEn': FieldValue.serverTimestamp(),
    });
    NotifyService.instance.send(NotifyKind.memorama, coupleId, ref.id);
    return ref.id;
  }

  Future<void> voltear(String coupleId, Memorama m, int i) =>
      _memoramas(coupleId).doc(m.id).update({
        'abiertas': [...m.abiertas, i],
      });

  /// Con dos cartas abiertas: si son pareja se quedan para quien las
  /// encontró (y sigue jugando); si no, se voltean y le toca al otro.
  Future<void> resolver(String coupleId, Memorama m, List<String> members) {
    if (m.abiertas.length != 2) return Future.value();
    final ref = _memoramas(coupleId).doc(m.id);
    if (m.acerto) {
      final total = m.parejas.length + 2;
      return ref.update({
        'abiertas': <int>[],
        'parejas.${m.abiertas[0]}': m.turno,
        'parejas.${m.abiertas[1]}': m.turno,
        if (total >= Memorama.totalCartas) ...{
          'estado': 'terminada',
          'terminadaEn': FieldValue.serverTimestamp(),
        },
      });
    }
    return ref.update({
      'abiertas': <int>[],
      'turno': members.firstWhere((u) => u != m.turno, orElse: () => m.turno),
    });
  }

  Future<int> cobrarMemorama(String coupleId, String uid, String id) =>
      PescaditosService.instance.ganarJuntos(
        coupleId,
        uid,
        tipo: Movimiento.memorama,
        coleccion: 'memoramas',
        partidaId: id,
        motivo: 'por terminar un memorama juntos',
      );

  // ---- Rompecabezas ----

  Stream<Rompecabezas?> watchRompecabezas(String coupleId) => _rompe(coupleId)
      .orderBy('creadaEn', descending: true)
      .limit(1)
      .snapshots()
      .map((q) => q.docs.isEmpty ? null : Rompecabezas.fromDoc(q.docs.first));

  Future<String> empezarRompecabezas(
    String coupleId,
    String uid, {
    required String foto,
    required int lado,
  }) async {
    final ref = _rompe(coupleId).doc();
    await ref.set({
      'por': uid,
      'foto': foto,
      'lado': lado,
      'orden': Rompecabezas.mezclar(lado),
      'turno': uid,
      'movs': 0,
      'estado': 'jugando',
      'creadaEn': FieldValue.serverTimestamp(),
    });
    NotifyService.instance.send(NotifyKind.rompecabezas, coupleId, ref.id);
    return ref.id;
  }

  /// Cambia dos piezas. Si una quedó en su lugar, sigue quien movió.
  Future<void> mover(
    String coupleId,
    Rompecabezas r,
    int a,
    int b,
    List<String> members,
  ) {
    final (orden, acierto) = r.cambiar(a, b);
    final listo = Rompecabezas(
      id: r.id,
      por: r.por,
      foto: r.foto,
      lado: r.lado,
      orden: orden,
      turno: r.turno,
    ).resuelto;
    return _rompe(coupleId).doc(r.id).update({
      'orden': orden,
      'movs': FieldValue.increment(1),
      'turno': acierto || listo
          ? r.turno
          : members.firstWhere((u) => u != r.turno, orElse: () => r.turno),
      if (listo) ...{
        'estado': 'terminada',
        'terminadaEn': FieldValue.serverTimestamp(),
      },
    });
  }

  Future<int> cobrarRompecabezas(String coupleId, String uid, String id) =>
      PescaditosService.instance.ganarJuntos(
        coupleId,
        uid,
        tipo: Movimiento.rompecabezas,
        coleccion: 'rompecabezas',
        partidaId: id,
        motivo: 'por armar un rompecabezas juntos',
      );

  // ---- Teléfono descompuesto ----

  CollectionReference<Map<String, dynamic>> _tel(String c) =>
      Db.coupleSub(c, 'telefonos');

  Stream<Telefono?> watchTelefono(String coupleId) =>
      _tel(coupleId)
          .orderBy('creadaEn', descending: true)
          .limit(1)
          .snapshots()
          .map((q) => q.docs.isEmpty ? null : Telefono.fromDoc(q.docs.first));

  Future<String> empezarTelefono(String coupleId, String uid) async {
    final ref = _tel(coupleId).doc();
    await ref.set({
      'por': uid,
      'progreso': <String, int>{},
      'estado': 'jugando',
      'creadaEn': FieldValue.serverTimestamp(),
      'version': Telefono.versionActual,
    });
    NotifyService.instance.send(NotifyKind.telefono, coupleId, ref.id);
    return ref.id;
  }

  /// Manda un mensaje al chat de la partida.
  Future<void> mandarTelefono(
    String coupleId,
    String telefonoId,
    String uid,
    String texto,
  ) async {
    final t = texto.trim();
    if (t.isEmpty) return;
    final m = Mensaje(
      uid: uid,
      texto: t.length > Telefono.maxMensaje
          ? t.substring(0, Telefono.maxMensaje)
          : t,
      en: DateTime.now().millisecondsSinceEpoch,
    );
    await _tel(coupleId).doc(telefonoId).update({
      'mensajes': FieldValue.arrayUnion([m.toMap()]),
    });
  }

  /// Lee un paso (una frase o un dibujo) de una cadena.
  Future<PasoTelefono?> paso(
    String coupleId,
    String telefonoId,
    String cadena,
    int n, {
    int version = 1,
  }) async {
    final d = await _tel(coupleId)
        .doc(telefonoId)
        .collection('pasos')
        .doc(Telefono.idPaso(cadena, n))
        .get();
    return PasoTelefono.fromDoc(d, version: version);
  }

  Future<List<PasoTelefono>> pasos(
    String coupleId,
    String telefonoId, {
    int version = 1,
  }) async {
    final q = await _tel(coupleId).doc(telefonoId).collection('pasos').get();
    return [for (final d in q.docs) ?PasoTelefono.fromDoc(d, version: version)];
  }

  /// Guarda los pasos de un turno y suma uno al progreso de [uid]. Si con
  /// esto los dos terminaron, la partida queda terminada.
  Future<void> jugarTurno(
    String coupleId,
    Telefono t,
    String uid,
    String otro,
    List<PasoTelefono> nuevos,
  ) async {
    final ref = _tel(coupleId).doc(t.id);
    final b = Db.instance.batch();
    for (final p in nuevos) {
      b.set(
        ref.collection('pasos').doc(Telefono.idPaso(p.cadena, p.paso)),
        p.toMap(),
      );
    }
    final hechos = t.hechos(uid) + 1;
    b.update(ref, {
      'progreso.$uid': hechos,
      if (hechos >= Telefono.turnos && t.hechos(otro) >= Telefono.turnos) ...{
        'estado': 'terminada',
        'terminadaEn': FieldValue.serverTimestamp(),
      },
    });
    await b.commit();
    NotifyService.instance.send(NotifyKind.telefono, coupleId, t.id);
  }

  /// Vota por el paso más loco de una cadena. Cada persona tiene una clave
  /// propia por cadena, así que puede cambiar su voto pero no votar dos veces.
  Future<void> corazonTelefono(
    String coupleId,
    String telefonoId,
    String uid,
    String cadena,
    int paso,
  ) =>
      _tel(coupleId)
          .doc(telefonoId)
          .update({'corazones.${Telefono.claveCorazon(uid, cadena)}': paso});

  Future<int> cobrarTelefono(String coupleId, String uid, String id) =>
      PescaditosService.instance.ganarJuntos(
        coupleId,
        uid,
        tipo: Movimiento.telefono,
        coleccion: 'telefonos',
        partidaId: id,
        motivo: 'por jugar al teléfono descompuesto',
      );

  // ---- Sudoku en pareja ----

  Stream<SudokuPareja?> watchSudoku(String coupleId) => _sudokus(coupleId)
      .orderBy('creadaEn', descending: true)
      .limit(1)
      .snapshots()
      .map((q) => q.docs.isEmpty ? null : SudokuPareja.fromDoc(q.docs.first));

  /// Empieza un sudoku para los dos. Con [inicial] y [solucion] repite uno
  /// (para reintentar el mismo tablero).
  Future<String> empezarSudoku(
    String coupleId,
    String uid,
    NivelSudoku nivel, {
    List<int>? inicial,
    List<int>? solucion,
  }) async {
    var t = inicial, s = solucion;
    if (t == null || s == null) (t, s) = GeneradorSudoku().generar(nivel);
    final ref = _sudokus(coupleId).doc();
    await ref.set({
      'por': uid,
      'nivel': nivel.name,
      'inicial': t,
      'solucion': s,
      'valores': t,
      'de': <String, String>{},
      'errores': 0,
      'sugerencias': Sudoku.maxSugerencias,
      'estado': 'jugando',
      'creadaEn': FieldValue.serverTimestamp(),
    });
    NotifyService.instance.send(NotifyKind.sudoku, coupleId, ref.id);
    return ref.id;
  }

  /// Hace una jugada sobre el tablero más reciente (en una transacción,
  /// por si los dos ponen números a la vez). [jugada] devuelve los
  /// cambios, o null si no hay nada que cambiar.
  Future<SudokuPareja?> jugarSudoku(
    String coupleId,
    String id,
    Map<String, Object>? Function(SudokuPareja s) jugada,
  ) {
    final ref = _sudokus(coupleId).doc(id);
    return Db.instance.runTransaction<SudokuPareja?>((tx) async {
      final s = SudokuPareja.fromDoc(await tx.get(ref));
      if (s == null) return null;
      final cambios = jugada(s);
      if (cambios == null) return s;
      tx.update(ref, cambios);
      return s;
    });
  }

  Future<int> cobrarSudoku(String coupleId, String uid, SudokuPareja s) =>
      PescaditosService.instance.ganarJuntos(
        coupleId,
        uid,
        tipo: Movimiento.sudoku,
        coleccion: 'sudokus',
        partidaId: s.id,
        motivo: 'por completar un sudoku juntos',
        cantidad: s.nivel.premio,
        extra: {'nivel': s.nivel.name},
      );
}
