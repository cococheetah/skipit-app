import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'membership_service.dart';

/// Firestore structure:
/// - skipit-queues/{queueId}
/// - users/{uid}/memberships/{queueId}
/// - users/{uid}/favorites/{queueId}
class CustomerQueueService {
  CustomerQueueService({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _functions = functions ?? FirebaseFunctions.instanceFor(region: 'europe-west3');

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  // ======== CALLABLES ========

  Future<Map<String, dynamic>> joinQueue(String queueId) async {
    final fn = _functions.httpsCallable('joinQueue');
    final res = await fn.call(<String, dynamic>{'queueId': queueId});
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<Map<String, dynamic>> leaveQueue(String queueId) async {
    final fn = _functions.httpsCallable('leaveQueue');
    final res = await fn.call(<String, dynamic>{'queueId': queueId});
    await MembershipService.instance.deleteMembership(queueId);
    return Map<String, dynamic>.from(res.data as Map);
  }

  // ======== QUEUE (BUSINESS) DOC STREAMS ========

  /// Stream the queue document at /skipit-queues/{queueId}
  Stream<DocumentSnapshot<Map<String, dynamic>>> watchQueue(String queueId) {
    return _firestore.collection('skipit-queues').doc(queueId).snapshots();
  }

  /// Stream all OPEN queues (useful for a discovery page).
  Stream<QuerySnapshot<Map<String, dynamic>>> watchOpenQueues() {
    return _firestore
        .collection('skipit-queues')
        .where('status', isEqualTo: 'open')
        .orderBy('name')
        .snapshots();
  }

  // ======== USER MEMBERSHIPS ========

  /// Stream the user's ACTIVE memberships in /users/{uid}/memberships
  /// Active = status in ['waiting','called'] (tweak list as needed).
  Stream<QuerySnapshot<Map<String, dynamic>>> watchMyActiveMemberships(
      String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('memberships')
        .where('status', whereIn: ['waiting', 'called'])
        .orderBy('joinedAt', descending: false)
        .snapshots();
  }

  /// Stream a single membership doc /users/{uid}/memberships/{queueId}
  Stream<DocumentSnapshot<Map<String, dynamic>>> watchMyMembership(
      String uid, String queueId) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('memberships')
        .doc(queueId)
        .snapshots();
  }

  Stream<List<Map<String, dynamic>>> watchMyActiveMembershipsWithQueue(
      String uid) {
    return watchMyActiveMemberships(uid).asyncMap((snap) async {
      final results = <Map<String, dynamic>>[];
      
      final futures = snap.docs.map((mDoc) async {
        final queueId = mDoc.id; // membership doc id == queueId
        final membershipData = mDoc.data();
        final qSnap = await _firestore
            .collection('skipit-queues')
            .doc(queueId)
            .get();

        return <String, dynamic>{
          'queueId': queueId,
          'membership': membershipData,
          'queue': qSnap.data(), // may be null if queue was deleted
        };
      }).toList();

      results.addAll(await Future.wait(futures));
      return results;
    });
  }
}
