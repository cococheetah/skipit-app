import 'package:cloud_functions/cloud_functions.dart';

class CustomerActions {
  final FirebaseFunctions _functions =
      FirebaseFunctions.instanceFor(region: 'us-central1');

  HttpsCallable _callable(String name) => _functions.httpsCallable(
        name,
        options: HttpsCallableOptions(
          timeout: const Duration(seconds: 20),
        ),
      );

  Future<void> joinQueue(String queueId) async {
    await _callable('joinQueue').call({'queueId': queueId});
  }

  Future<void> leaveQueue(String queueId) async {
    await _callable('leaveQueue').call({'queueId': queueId});
  }
}