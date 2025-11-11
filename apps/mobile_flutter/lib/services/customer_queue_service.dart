import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

class CustomerQueueService {
  final _firestore = FirebaseFirestore.instance;
  final _functions = FirebaseFunctions.instance;

  Stream<QuerySnapshot<Map<String, dynamic>>> watchQueues() {
    return _firestore
        .collection('skipit-queues')
        .where('status', isEqualTo: 'open')
        .orderBy('name')
        .snapshots();
  }

  Future<Map<String, dynamic>> joinQueue(String queueId) async {
    final fn = _functions.httpsCallable('joinQueue');
    final res = await fn.call({'queueId': queueId});
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<Map<String, dynamic>> leaveQueue(String queueId) async {
    final fn = FirebaseFunctions.instanceFor(region: 'us-central1').httpsCallable('leaveQueue');
    final res = await fn.call({'queueId': queueId});
    return Map<String, dynamic>.from(res.data as Map);
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchMyActiveMemberships(String uid) {
    return _firestore
        .collectionGroup('members')
        .where('userId', isEqualTo: uid)
        .where('status', whereIn: ['waiting', 'called', 'left'])
        .snapshots();
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchMyMembership(
      String queueId, String uid) {
    return _firestore
        .collection('skipit-queues')
        .doc(queueId)
        .collection('members')
        .doc(uid)
        .snapshots();
  }
}