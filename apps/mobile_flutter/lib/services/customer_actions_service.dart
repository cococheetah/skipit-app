import 'package:cloud_functions/cloud_functions.dart';
import 'membership_service.dart';

// thin client for customer side Cloud Functions like join and leave
class CustomerActions {
  final FirebaseFunctions _functions =
      FirebaseFunctions.instanceFor(region: 'europe-west3');

  // little helper so we do not repeat options every time
  HttpsCallable _callable(String name) => _functions.httpsCallable(
        name,
        options: HttpsCallableOptions(
          timeout: const Duration(seconds: 20),
        ),
      );

  // join queue callable plus make sure our local membership doc stays in sync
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

  // leave queue callable and clean up membership docs (supports edge cases where ids differ)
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
