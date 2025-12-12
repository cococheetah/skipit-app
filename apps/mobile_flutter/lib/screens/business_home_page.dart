import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../services/auth_service.dart';
import '../services/business_actions_service.dart';
import '../services/user_service.dart';

// business side home screen where they manage a single queue
class BusinessHomePage extends StatefulWidget {
  const BusinessHomePage({super.key});

  @override
  State<BusinessHomePage> createState() => _BusinessHomePageState();
}

class _BusinessHomePageState extends State<BusinessHomePage> {
  // entry point for business actions that hit Cloud Functions or Firestore
  final _businessActions = BusinessActions();
  bool _serving = false;

  // serve whoever is currently first in line
  Future<void> _serveNext(String queueId) async {
    if (_serving) return;
    setState(() => _serving = true);
    try {
      int? partySize;
      try {
        final snap = await FirebaseFirestore.instance
            .collection('skipit-queues')
            .doc(queueId)
            .collection('members')
            .where('status', isEqualTo: 'waiting')
            .orderBy('joinedAt')
            .limit(1)
            .get();
        if (snap.docs.isNotEmpty) {
          final ps = snap.docs.first.data()['partySize'];
          if (ps is num) partySize = ps.toInt();
        }
      } catch (_) {}

      final served = await _businessActions.serveNext(queueId);
      if (!mounted) return;
      final partyMsg =
          (partySize != null && served > 0) ? 'party of $partySize' : null;
      final label = partyMsg ?? '$served customer(s)';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Served $label.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to dequeue: $e')),
      );
    } finally {
      if (mounted) setState(() => _serving = false);
    }
  }

  // serve a specific member if we already know their id
  Future<void> _serveSpecific(
    String queueId,
    String memberId, {
    int? partySize,
  }) async {
    if (_serving) return;
    setState(() => _serving = true);
    try {
      final ok = await _businessActions.serveMember(queueId, memberId);
      if (!mounted) return;
      final msg = ok
          ? 'Removed ${partySize != null ? 'party of $partySize' : 'customer'} from queue.'
          : 'Nothing to serve.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to dequeue: $e')),
      );
    } finally {
      if (mounted) setState(() => _serving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // if business is not logged in anymore, send them back to login
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        context.go('/login');
      });
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Business Home'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: () async {
              await AuthService().signOut();
              if (context.mounted) context.go('/login');
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      // first figure out which queue this business actually owns
      body: FutureBuilder<String?>(
        future: UserService.instance.fetchOwnedQueueId(user.uid),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data == null) {
            return _EmptyState(
              message:
                  'No queue found for this account yet. Create one from the business signup flow.',
              onBack: () => context.go('/signup'),
            );
          }

          final queueId = snapshot.data!;

          // then watch that single queue document in real time
          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('skipit-queues')
                .doc(queueId)
                .snapshots(),
            builder: (context, queueSnap) {
              if (queueSnap.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (!queueSnap.hasData || !queueSnap.data!.exists) {
                return _EmptyState(
                  message:
                      'We could not load your queue. It may have been deleted.',
                  onBack: () => context.go('/signup'),
                );
              }

              final data = queueSnap.data!.data() ?? {};
              final name = (data['name'] ?? 'Your Queue').toString();
              final category = (data['category'] ?? 'Business').toString();
              final waiting = (data['waitingCount'] ?? 0) is num
                  ? (data['waitingCount'] as num).toInt()
                  : 0;
              final status = (data['status'] ?? 'open').toString();

              return Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$category • Status: ${status.toUpperCase()}',
                      style: TextStyle(color: Colors.grey[700]),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 2,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(Icons.people_alt_rounded,
                                  color: Colors.blue, size: 30),
                            ),
                            const SizedBox(width: 14),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Current queue size',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '$waiting waiting',
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      ElevatedButton.icon(
                        onPressed:
                              _serving || waiting <= 0 ? null : () => _serveNext(queueId),
                          icon: _serving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.playlist_remove_rounded),
                          label: const Text('Serve next'),
                        ),
                        const SizedBox(width: 12)
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Queue ID: $queueId',
                      style: TextStyle(color: Colors.grey[700]),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'More business tools coming soon..!',
                      style: TextStyle(color: Colors.grey[800], height: 1.4),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: _WaitingList(
                        queueId: queueId,
                        serving: _serving,
                        onServeMember: (memberId, partySize) =>
                            _serveSpecific(queueId, memberId, partySize: partySize),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// list of everyone still waiting in this queue
class _WaitingList extends StatelessWidget {
  const _WaitingList({
    required this.queueId,
    required this.serving,
    required this.onServeMember,
  });

  final String queueId;
  final bool serving;
  final void Function(String memberId, int? partySize) onServeMember;

  @override
  Widget build(BuildContext context) {
    // only look at members who are still marked as waiting
    final query = FirebaseFirestore.instance
        .collection('skipit-queues')
        .doc(queueId)
        .collection('members')
        .where('status', isEqualTo: 'waiting')
        .orderBy('joinedAt', descending: false);

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: query.snapshots(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snap.data?.docs ?? const [];
        if (docs.isEmpty) {
          return Center(
            child: Text(
              'No one waiting right now.',
              style: TextStyle(color: Colors.grey[700]),
            ),
          );
        }

        return ListView.separated(
          itemCount: docs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, i) {
            final d = docs[i];
            final data = d.data();
            final partySize = (data['partySize'] is num)
                ? (data['partySize'] as num).toInt()
                : 1;
            final pos = (data['position'] is num)
                ? (data['position'] as num).toInt()
                : i + 1;
            return Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: Colors.blue.shade50,
                  child: Text(
                    '$pos',
                    style: const TextStyle(color: Colors.blue),
                  ),
                ),
                title: Text('Party of $partySize'),
                subtitle: Text(
                  'Member ID: ${d.id}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.grey[700]),
                ),
                trailing: TextButton(
                  onPressed: serving ? null : () => onServeMember(d.id, partySize),
                  child: serving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Serve now'),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// simple empty state when this business does not have a queue set up yet
class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.message, required this.onBack});
  final String message;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.store_mall_directory_outlined,
                size: 64, color: Colors.grey),
            const SizedBox(height: 12),
            Text(
              message,
              style: TextStyle(color: Colors.grey[700]),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: onBack,
              child: const Text('Create Business'),
            ),
          ],
        ),
      ),
    );
  }
}
