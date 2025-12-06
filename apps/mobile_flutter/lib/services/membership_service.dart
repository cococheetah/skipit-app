import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// users/{uid}/memberships/{queueId}
class MembershipService {
  MembershipService._();
  static final instance = MembershipService._();

  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('No logged-in user');
    }
    return user.uid;
  }

  CollectionReference<Map<String, dynamic>> _membershipCollection() {
    return _db
        .collection('users')
        .doc(_uid)
        .collection('memberships');
  }

  /// create or update a membership doc for this user
  Future<void> upsertMembership(
    String queueId, {
    String status = 'waiting',
    int? partySize,
  }) async {
    await _membershipCollection().doc(queueId).set(
      {
        'queueId': queueId,
        'status': status,
        'joinedAt': FieldValue.serverTimestamp(),
        'userId': _uid,
        if (partySize != null) 'partySize': partySize,
      },
      SetOptions(merge: true),
    );
  }

  /// remove a membership doc
  Future<void> deleteMembership(String queueId) async {
    await _membershipCollection().doc(queueId).delete();
  }
}