import 'package:cloud_functions/cloud_functions.dart';

class BusinessQueueService {
  final _functions = FirebaseFunctions.instance;

  Future<Map<String, dynamic>> createQueue({
    required String businessId,
    required String locationId,
    required String name,
    int averageServiceSeconds = 300,
    int maxPartySize = 6,
  }) async {
    final fn = _functions.httpsCallable('createQueue');
    final res = await fn.call({
      'businessId': businessId,
      'locationId': locationId,
      'settings': {
        'name': name,
        'averageServiceSeconds': averageServiceSeconds,
        'maxPartySize': maxPartySize,
      }
    });
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> openQueue(String businessId, String locationId, String queueId) async {
    await _functions.httpsCallable('openQueue').call({
      'businessId': businessId, 'locationId': locationId, 'queueId': queueId
    });
  }

  Future<void> closeQueue(String businessId, String locationId, String queueId) async {
    await _functions.httpsCallable('closeQueue').call({
      'businessId': businessId, 'locationId': locationId, 'queueId': queueId
    });
  }

  Future<Map<String, dynamic>> callNext(String businessId, String locationId, String queueId) async {
    final res = await _functions.httpsCallable('callNext').call({
      'businessId': businessId, 'locationId': locationId, 'queueId': queueId
    });
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<Map<String, dynamic>> peekQueue(String businessId, String locationId, String queueId) async {
    final res = await _functions.httpsCallable('peekQueue').call({
      'businessId': businessId, 'locationId': locationId, 'queueId': queueId
    });
    return Map<String, dynamic>.from(res.data as Map);
  }
}
