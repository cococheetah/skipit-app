import 'package:cloud_firestore/cloud_firestore.dart';

// tiny wrapper around /users docs so we keep role and metadata in one place
class UserService {
  UserService._();
  static final instance = UserService._();

  final _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _users() =>
      _db.collection('users');

  // upsert a user record with role info (customer vs business) and optional business fields
  Future<void> saveUserRole({
    required String uid,
    required String role,
    required String email,
    String? businessName,
    String? ownedQueueId,
  }) {
    return _users().doc(uid).set({
      'role': role,
      'email': email,
      if (businessName != null && businessName.isNotEmpty)
        'businessName': businessName,
      if (ownedQueueId != null && ownedQueueId.isNotEmpty)
        'ownedQueueId': ownedQueueId,
      'updatedAt': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // read the role back and default to "customer" if we do not have anything stored
  Future<String> fetchUserRole(String uid) async {
    final snap = await _users().doc(uid).get();
    final data = snap.data();
    final role = data?['role'];
    if (role is String && role.isNotEmpty) {
      return role;
    }
    return 'customer';
  }

  // for business users, this grabs the queue id they own so we can route them correctly
  Future<String?> fetchOwnedQueueId(String uid) async {
    final snap = await _users().doc(uid).get();
    final data = snap.data();
    final ownedQueueId = data?['ownedQueueId'];
    if (ownedQueueId is String && ownedQueueId.isNotEmpty) {
      return ownedQueueId;
    }
    return null;
  }
}
