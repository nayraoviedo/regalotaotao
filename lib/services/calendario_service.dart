import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/calendario.dart';
import 'db.dart';
import 'notify_service.dart';

export '../models/calendario.dart';

/// Planes con fecha del calendario (`couples/{id}/planes`).
///
/// El Worker avisa a los dos cuando llega `avisarEn` (una hora antes, o a
/// las 9 si es de todo el día) y borra ese campo para no repetir.
class CalendarioService {
  CalendarioService._();
  static final instance = CalendarioService._();

  CollectionReference<Map<String, dynamic>> _planes(String coupleId) =>
      Db.coupleSub(coupleId, 'planes');

  Stream<List<Plan>> watchPlanes(String coupleId) =>
      _planes(coupleId)
          .orderBy('en')
          .snapshots()
          .map((q) => [for (final d in q.docs) ?Plan.fromDoc(d)]);

  Future<void> crear(
    String coupleId,
    String uid,
    Map<String, Object?> datos,
  ) async {
    final ref = _planes(coupleId).doc();
    await ref.set({
      ...datos,
      'creadoPor': uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    NotifyService.instance.send(NotifyKind.plan, coupleId, ref.id);
  }

  Future<void> editar(String coupleId, String id, Map<String, Object?> datos) =>
      _planes(coupleId).doc(id).update(datos);

  Future<void> borrar(String coupleId, String id) =>
      _planes(coupleId).doc(id).delete();
}
