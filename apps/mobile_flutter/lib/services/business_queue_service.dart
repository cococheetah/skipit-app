import 'package:cloud_functions/cloud_functions.dart';

// Cloud Function helpers for creating and toggling queues on the business side
class BusinessQueueService {
  final _functions = FirebaseFunctions.instance;

  Future<Map<String, dynamic>> createQueue({
    required String name,
    int averageServiceSeconds = 300,
    int maxPartySize = 6,
  }) async {
    final fn = _functions.httpsCallable('createQueue');
    final res = await fn.call({
      'settings': {
        'name': name,
        'averageServiceSeconds': averageServiceSeconds,
        'maxPartySize': maxPartySize,
      }
    });
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> openQueue(String queueId) async =>
      _functions.httpsCallable('openQueue').call({'queueId': queueId});

  Future<void> closeQueue(String queueId) async =>
      _functions.httpsCallable('closeQueue').call({'queueId': queueId});
}
