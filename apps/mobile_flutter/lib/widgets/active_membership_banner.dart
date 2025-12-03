import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../services/membership_service.dart';

class ActiveMembershipBanner extends StatelessWidget {
  const ActiveMembershipBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const SizedBox.shrink();

    final firestore = FirebaseFirestore.instance;
    final functions = FirebaseFunctions.instance;

    // Listen across ALL queues for this user's active membership(s)
    final stream = firestore
        .collectionGroup('members')
        .where('userId', isEqualTo: uid)
        .where('status', whereIn: ['waiting', 'called'])
        .snapshots();

    Future<void> leave(String queueId) async {
      final fn = functions.httpsCallable('leaveQueue');
      await fn.call({'queueId': queueId});
      await MembershipService.instance.deleteMembership(queueId);
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snap) {
        if (!snap.hasData || snap.data!.docs.isEmpty) {
          return const SizedBox.shrink();
        }

        // If you only allow one active queue, just take the first.
        final memberDoc = snap.data!.docs.first;
        final data = memberDoc.data();
        final status = (data['status'] as String?) ?? 'waiting';

        // Extract queueId from path: skipit-queues/{queueId}/members/{uid}
        final segments = memberDoc.reference.path.split('/');
        final queueId = segments.length >= 2 ? segments[1] : null;

        return Material( // keeps proper ink/shape when placed over different pages
          color: Colors.transparent,
          child: Card(
            margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            color: Theme.of(context).colorScheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.hourglass_bottom_rounded, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      queueId == null
                          ? "You're in a queue ($status)."
                          : "You're in queue $queueId ($status).",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 12),
                  TextButton.icon(
                    icon: const Icon(Icons.logout),
                    label: const Text('Leave'),
                    onPressed: (queueId == null)
                        ? null
                        : () async {
                            try {
                              await leave(queueId);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Left the queue')),
                              );
                            } catch (e) {
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Leave failed: $e')),
                              );
                            }
                          },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
