import 'package:cloud_functions/cloud_functions.dart';

// business side Cloud Functions entry points for peeking and serving queue members
class BusinessActions {
  final _functions = FirebaseFunctions.instanceFor(region: 'europe-west3');

  /// returns how many members were served (int)
  Future<int> serveNext(String queueId, {int count = 1}) async {
    final fn = _functions.httpsCallable('serveNext');
    final res = await fn.call(<String, dynamic>{
      'queueId': queueId,
      'count': count,
    });
    final data = Map<String, dynamic>.from(res.data as Map);
    return (data['served'] ?? 0) as int;
  }

  /// fetch counts/ETA snapshot from existing callable
  Future<Map<String, dynamic>> peekQueue(String queueId) async {
    final fn = _functions.httpsCallable('peekQueue');
    final res = await fn.call(<String, dynamic>{'queueId': queueId});
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> updateStatus(String queueId, String status) async {
    final fn = _functions.httpsCallable('updateQueueSettings');
    await fn.call(<String, dynamic>{
      'queueId': queueId,
      'patch': {'status': status},
    });
  }

  Future<void> updateLocation(String queueId, String location) async {
    final fn = _functions.httpsCallable('updateQueueSettings');
    await fn.call(<String, dynamic>{
      'queueId': queueId,
      'patch': {'location': location},
    });
  }

  Future<bool> serveMember(String queueId, String memberId) async {
    final fn = _functions.httpsCallable('serveMember');
    final res = await fn.call(<String, dynamic>{
      'queueId': queueId,
      'memberId': memberId,
    });
    final data = Map<String, dynamic>.from(res.data as Map);
    return data['served'] == true;
  }
}