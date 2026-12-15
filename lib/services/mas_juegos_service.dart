import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/mas_juegos.dart';
import 'db.dart';
import 'notify_service.dart';
import 'pescaditos_service.dart';

export '../models/mas_juegos.dart';

/// Responde rápido, Cuatro en línea y Escondidas del gatito bebé.
class MasJuegosService {
  MasJuegosService._();
  static final instance = MasJuegosService._();

  CollectionReference<Map<String, dynamic>> _col(String c, String nombre) =>
      Db.coupleSub(c, nombre);

  Stream<List<T>> _ultimas<T>(
    String coupleId,
    String col,
    T? Function(DocumentSnapshot<Map<String, dynamic>>) de,
  ) => _col(coupleId, col)
      .orderBy('creadaEn', descending: true)
      .limit(30)
      .snapshots()
      .map((q) => [for (final d in q.docs) ?de(d)]);

  Future<int> _cobrar(
    String coupleId,
    String uid,
    String tipo,
    String col,
    String id,
    String motivo,
  ) => PescaditosService.instance.ganarJuntos(
    coupleId,
    uid,
    tipo: tipo,
    coleccion: col,
    partidaId: id,
    motivo: motivo,
  );

  // ---- Responde rápido ----

  Stream<List<Rapido>> watchRapido(String coupleId) =>
      _ultimas(coupleId, 'rapido', Rapido.fromDoc);

  /// Empieza una partida nueva (sin respuestas todavía).
  Future<String> nuevaRapido(
    String coupleId,
    String uid,
    List<int> categorias,
  ) async {
    final ref = _col(coupleId, 'rapido').doc();
    await ref.set({
      'por': uid,
      'categorias': categorias,
      'respuestas': <String, Object?>{},
      'estado': 'jugando',
      'creadaEn': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  /// Guarda las 5 respuestas de [uid]. Si la pareja ya había respondido,
  /// la partida termina.
  Future<void> responderRapido(
    String coupleId,
    String uid,
    String id,
    List<String> respuestas,
  ) async {
    final ref = _col(coupleId, 'rapido').doc(id);
    await Db.instance.runTransaction((tx) async {
      final p = Rapido.fromDoc(await tx.get(ref));
      if (p == null || p.respondio(uid) || p.terminada) return;
      tx.update(ref, {
        'respuestas.$uid': [
          for (final r in respuestas)
            r.trim().length > Rapido.maxRespuesta
                ? r.trim().substring(0, Rapido.maxRespuesta)
                : r.trim(),
        ],
        'estado': p.respuestas.isEmpty ? 'jugando' : 'terminada',
      });
    });
    NotifyService.instance.send(NotifyKind.rapido, coupleId, id);
  }

  Future<int> cobrarRapido(String coupleId, String uid, String id) => _cobrar(
    coupleId,
    uid,
    Movimiento.rapido,
    'rapido',
    id,
    'por jugar a responde rápido',
  );

  // ---- Cuatro en línea ----

  Stream<List<Cuatro>> watchCuatro(String coupleId) =>
      _ultimas(coupleId, 'cuatro', Cuatro.fromDoc);

  Future<void> nuevaCuatro(String coupleId, String uid) =>
      _col(coupleId, 'cuatro').doc().set({
        'por': uid,
        'jugadas': <int>[],
        'alturas': List.filled(Cuatro.columnas, 0),
        'estado': 'jugando',
        'creadaEn': FieldValue.serverTimestamp(),
      });

  /// [uid] suelta su ficha en [col].
  Future<void> jugarCuatro(
    String coupleId,
    String uid,
    String id,
    int col,
  ) async {
    final ref = _col(coupleId, 'cuatro').doc(id);
    final ok = await Db.instance.runTransaction<bool>((tx) async {
      final p = Cuatro.fromDoc(await tx.get(ref));
      if (p == null || !p.teToca(uid) || !p.cabe(col)) return false;
      final (jugadas, fin, ganador) = p.jugar(uid, col);
      final alturas = p.alturas..[col] += 1;
      tx.update(ref, {
        'jugadas': jugadas,
        'alturas': alturas,
        if (fin) ...{'estado': 'terminada', 'ganador': ganador},
      });
      return true;
    });
    if (ok) NotifyService.instance.send(NotifyKind.cuatro, coupleId, id);
  }

  Future<int> cobrarCuatro(String coupleId, String uid, String id) => _cobrar(
    coupleId,
    uid,
    Movimiento.cuatro,
    'cuatro',
    id,
    'por jugar a cuatro en línea',
  );

  // ---- Escondidas ----

  Stream<List<Escondidas>> watchEscondidas(String coupleId) =>
      _ultimas(coupleId, 'escondidas', Escondidas.fromDoc);

  Future<void> esconder(
    String coupleId,
    String uid,
    int escondite,
    String bebe,
  ) async {
    final ref = _col(coupleId, 'escondidas').doc();
    await ref.set({
      'por': uid,
      'escondite': escondite,
      'bebe': bebe,
      'intentos': <int>[],
      'estado': 'buscando',
      'creadaEn': FieldValue.serverTimestamp(),
    });
    NotifyService.instance.send(NotifyKind.escondidas, coupleId, ref.id);
  }

  /// Busca en [lugar]. Termina si lo encontró o si se acabaron los
  /// intentos.
  Future<void> buscar(String coupleId, String id, int lugar) async {
    final ref = _col(coupleId, 'escondidas').doc(id);
    final fin = await Db.instance.runTransaction<bool>((tx) async {
      final p = Escondidas.fromDoc(await tx.get(ref));
      if (p == null || p.terminada || p.intentos.contains(lugar)) return false;
      final intentos = [...p.intentos, lugar];
      final termina =
          lugar == p.escondite || intentos.length >= Escondidas.maxIntentos;
      tx.update(ref, {
        'intentos': intentos,
        'estado': termina ? 'terminada' : 'buscando',
      });
      return termina;
    });
    if (fin) NotifyService.instance.send(NotifyKind.escondidas, coupleId, id);
  }

  Future<int> cobrarEscondidas(String coupleId, String uid, String id) =>
      _cobrar(
        coupleId,
        uid,
        Movimiento.escondidas,
        'escondidas',
        id,
        'por jugar a las escondidas',
      );
}
