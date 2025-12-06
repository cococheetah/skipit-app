import 'package:cloud_functions/cloud_functions.dart';
import 'membership_service.dart';

class CustomerActions {
  final FirebaseFunctions _functions =
      FirebaseFunctions.instanceFor(region: 'europe-west3');

  HttpsCallable _callable(String name) => _functions.httpsCallable(
        name,
        options: HttpsCallableOptions(
          timeout: const Duration(seconds: 20),
        ),
      );

  Future<void> joinQueue(String queueId, {int? partySize}) async {
    await _callable('joinQueue').call({
      'queueId': queueId,
      if (partySize != null) 'partySize': partySize,
    });
    // ensure the user's memberships collection has this queue added
    await MembershipService.instance.upsertMembership(
      queueId,
      partySize: partySize,
    );
  }

  Future<void> leaveQueue(
    String queueId, {
    String? membershipDocId,
  }) async {
    await _callable('leaveQueue').call({'queueId': queueId});
    await MembershipService.instance.deleteMembership(queueId);
    if (membershipDocId != null && membershipDocId != queueId) {
      await MembershipService.instance.deleteMembership(membershipDocId);
    }
  }
}
