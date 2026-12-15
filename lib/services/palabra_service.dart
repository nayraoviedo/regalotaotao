import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/palabra.dart';
import '../models/verdades.dart';
import 'db.dart';
import 'notify_service.dart';
import 'pescaditos_service.dart';

export '../models/palabra.dart';
export '../models/verdades.dart';

/// La palabra del día para dos y "Dos verdades y una mentira".
class PalabraService {
  PalabraService._();
  static final instance = PalabraService._();

  CollectionReference<Map<String, dynamic>> _palabras(String c) =>
      Db.coupleSub(c, 'palabras');
  CollectionReference<Map<String, dynamic>> _verdades(String c) =>
      Db.coupleSub(c, 'verdades');

  /// El día de la palabra: el mismo para los dos aunque vivan en países
  /// distintos (cambia a medianoche UTC).
  static String hoy([DateTime? ahora]) =>
      PescaditosService.dia((ahora ?? DateTime.now()).toUtc());

  // ---- Palabra del día ----

  Stream<PalabraDelDia?> watchHoy(String coupleId) =>
      _palabras(coupleId).doc(hoy()).snapshots().map(PalabraDelDia.fromDoc);

  /// Prueba [intento] en la palabra de hoy. Si con eso terminaron los dos,
  /// la partida queda terminada. Devuelve cómo quedó.
  Future<PalabraDelDia?> intentar(
    String coupleId,
    String uid,
    String intento,
    List<String> miembros,
  ) async {
    final dia = hoy();
    final ref = _palabras(coupleId).doc(dia);
    final antes = PalabraDelDia.fromDoc(await ref.get());
    final p = await Db.instance.runTransaction<PalabraDelDia?>((tx) async {
      final snap = await tx.get(ref);
      final actual =
          PalabraDelDia.fromDoc(snap) ??
          PalabraDelDia(dia: dia, palabra: PalabraDelDia.palabraDe(dia));
      if (actual.termino(uid) || !PalabraDelDia.valida(intento)) return null;
      final mios = [...actual.de(uid), intento];
      final despues = PalabraDelDia(
        dia: dia,
        palabra: actual.palabra,
        intentos: {...actual.intentos, uid: mios},
      );
      final todos = miembros.every(despues.termino);
      if (!snap.exists) {
        tx.set(ref, {
          'palabra': actual.palabra,
          'intentos': {uid: mios},
          'estado': todos ? 'terminada' : 'jugando',
          'creadaEn': FieldValue.serverTimestamp(),
        });
      } else {
        tx.update(ref, {
          'intentos.$uid': mios,
          if (todos) ...{
            'estado': 'terminada',
            'terminadaEn': FieldValue.serverTimestamp(),
          },
        });
      }
      return PalabraDelDia(
        dia: dia,
        palabra: actual.palabra,
        intentos: despues.intentos,
        estado: todos ? 'terminada' : 'jugando',
        cobros: actual.cobros,
      );
    });
    // Al terminar, le avisamos a la pareja.
    if (p != null && p.termino(uid) && !(antes?.termino(uid) ?? false)) {
      NotifyService.instance.send(NotifyKind.palabra, coupleId, dia);
    }
    return p;
  }

  Future<int> cobrarPalabra(String coupleId, String uid, String dia) =>
      PescaditosService.instance.ganarJuntos(
        coupleId,
        uid,
        tipo: Movimiento.palabra,
        coleccion: 'palabras',
        partidaId: dia,
        motivo: 'por jugar la palabra del día',
      );

  // ---- Dos verdades y una mentira ----

  /// Las últimas partidas (la primera es la más nueva).
  Stream<List<Verdades>> watchVerdades(String coupleId) =>
      _verdades(coupleId)
          .orderBy('creadaEn', descending: true)
          .limit(50)
          .snapshots()
          .map((q) => [for (final d in q.docs) ?Verdades.fromDoc(d)]);

  Future<void> escribirVerdades(
    String coupleId,
    String uid,
    List<String> frases,
    int mentira,
  ) async {
    final ref = _verdades(coupleId).doc();
    await ref.set({
      'de': uid,
      'frases': [for (final f in frases) f.trim()],
      'mentira': mentira,
      'estado': 'esperando',
      'creadaEn': FieldValue.serverTimestamp(),
    });
    NotifyService.instance.send(NotifyKind.verdades, coupleId, ref.id);
  }

  Future<void> adivinarMentira(String coupleId, String id, int cual) async {
    await _verdades(coupleId).doc(id).update({
      'respuesta': cual,
      'estado': 'terminada',
      'respondidaEn': FieldValue.serverTimestamp(),
    });
    NotifyService.instance.send(NotifyKind.verdades, coupleId, id);
  }

  Future<int> cobrarVerdades(String coupleId, String uid, String id) =>
      PescaditosService.instance.ganarJuntos(
        coupleId,
        uid,
        tipo: Movimiento.verdades,
        coleccion: 'verdades',
        partidaId: id,
        motivo: 'por jugar a dos verdades y una mentira',
      );
}
