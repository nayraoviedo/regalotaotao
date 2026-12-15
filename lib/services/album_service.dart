import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/album.dart';
import 'db.dart';

export '../models/album.dart';

/// El álbum de fotos de la pared de la casita (`couples/{id}/album`).
class AlbumService {
  AlbumService._();
  static final instance = AlbumService._();

  CollectionReference<Map<String, dynamic>> _album(String coupleId) =>
      Db.coupleSub(coupleId, 'album');

  Stream<List<FotoAlbum>> watch(String coupleId) =>
      _album(coupleId)
          .orderBy('en', descending: true)
          .snapshots()
          .map((q) => [for (final d in q.docs) ?FotoAlbum.fromDoc(d)]);

  Future<void> agregar(String coupleId, String uid, String jpg, String pie) =>
      _album(coupleId).add({
        'jpg': jpg,
        'de': uid,
        'pie': pie.trim(),
        'en': FieldValue.serverTimestamp(),
      });

  Future<void> cambiarPie(String coupleId, String id, String pie) =>
      _album(coupleId).doc(id).update({'pie': pie.trim()});

  Future<void> borrar(String coupleId, String id) =>
      _album(coupleId).doc(id).delete();
}
