import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/customer_queue_service.dart';

// simple list of queues the current user is currently in
class MyQueuesPage extends StatelessWidget {
  const MyQueuesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Scaffold(
        body: Center(
          child: Text('Sign in to see your active queues'),
        ),
      );
    }

    final service = CustomerQueueService();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Queues'),
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: service.watchMyActiveMembershipsWithQueue(user.uid),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Text('Error loading queues: ${snapshot.error}'),
            );
          }

          final items = snapshot.data ?? [];

          if (items.isEmpty) {
            return const Center(
              child: Text('You are not in any queues right now.'),
            );
          }

          return ListView.builder(
            itemCount: items.length,
            itemBuilder: (context, index) {
              final entry = items[index];

              final membership =
                  (entry['membership'] as Map<String, dynamic>?) ?? {};
              final queue =
                  (entry['queue'] as Map<String, dynamic>?) ?? {};

              final name = queue['name'] as String? ?? 'Queue';
              final status = membership['status'] as String? ?? 'waiting';
              final position = membership['position'];

              String subtitle = 'Status: $status';
              if (position != null) {
                subtitle += ' • Position: $position';
              }

              return ListTile(
                leading: const Icon(Icons.queue),
                title: Text(name),
                subtitle: Text(subtitle),
              );
            },
          );
        },
      ),
    );
  }
}
