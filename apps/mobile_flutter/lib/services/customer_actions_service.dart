import 'package:cloud_functions/cloud_functions.dart';

class CustomerActions {
  final FirebaseFunctions _functions =
      FirebaseFunctions.instanceFor(region: 'us-central1');

  final String _joinQueueUrl =
      'https://us-central1-skipit-flutter.cloudfunctions.net/joinQueue';

  Future<void> joinQueue(String queueId) async {
    final callable = _functions.httpsCallableFromUrl(_joinQueueUrl);
    await callable.call({'queueId': queueId});
  }

  Future<void> leaveQueue(String queueId) async {
    final callable = FirebaseFunctions.instanceFor(region: 'us-central1').httpsCallable('leaveQueue');
    await callable.call({'queueId': queueId});
  }
}