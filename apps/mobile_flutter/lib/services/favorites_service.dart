import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FavoritesService {
  FavoritesService._();
  static final instance = FavoritesService._();

  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('No logged-in user');
    }
    return user.uid;
  }

  CollectionReference<Map<String, dynamic>> _favoritesCollection() {
    return _db
        .collection('users')
        .doc(_uid)
        .collection('favorites');
  }

  /// Stream of favorite queue IDs for current user
  Stream<Set<String>> favoriteIdsStream() {
    return _favoritesCollection().snapshots().map(
      (snapshot) => snapshot.docs
          .map((doc) => doc.data()['queueId'] as String)
          .toSet(),
    );
  }

  Future<void> addFavorite(String queueId) async {
    final ref = _favoritesCollection().doc(queueId);
    await ref.set({
      'queueId': queueId,
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> removeFavorite(String queueId) async {
    final ref = _favoritesCollection().doc(queueId);
    await ref.delete();
  }

  /// Convenience toggle
  Future<void> toggleFavorite(String queueId, bool isCurrentlyFavorite) async {
    if (isCurrentlyFavorite) {
      await removeFavorite(queueId);
    } else {
      await addFavorite(queueId);
    }
  }
}
