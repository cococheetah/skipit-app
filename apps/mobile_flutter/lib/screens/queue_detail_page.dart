import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/queue_item.dart';
import '../services/favorites_service.dart';

import '../services/customer_actions_service.dart';
import 'package:cloud_functions/cloud_functions.dart'; 

// full screen view for a single queue with join and favorite actions
class QueueDetailPage extends StatelessWidget {
  const QueueDetailPage({super.key, required this.item});
  final QueueItem item;

  @override
  Widget build(BuildContext context) {
    final favoritesService = FavoritesService.instance;
    final actions = CustomerActions();
    final user = FirebaseAuth.instance.currentUser;
    final isLoggedIn = user != null;
    Color statusColor(String status) {
      final s = status.trim().toLowerCase();
      if (s == 'closed') return Colors.redAccent;
      if (s == 'preparing') return Colors.orange;
      return Colors.green;
    }

    String statusLabel(String status) {
      if (status.isEmpty) return 'Open';
      return status[0].toUpperCase() + status.substring(1);
    }

    final isClosedOrPreparing = !item.isOpen;
    final joinDisabled = !isLoggedIn || isClosedOrPreparing;

    return Scaffold(
      appBar: AppBar(
        title: Text(item.name),
        actions: [
          // keep the heart icon in sync with the favorites collection
          StreamBuilder<Set<String>>(
            stream: favoritesService.favoriteIdsStream(),
            builder: (context, snapshot) {
              final favoriteIds = snapshot.data ?? <String>{};
              final isFavorite = favoriteIds.contains(item.id);

              return IconButton(
                tooltip: isFavorite ? 'Remove from favorites' : 'Add to favorites',
                icon: Icon(
                  isFavorite ? Icons.favorite : Icons.favorite_border,
                  color: isFavorite ? Colors.red : null,
                ),
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  final user = FirebaseAuth.instance.currentUser;
                  if (user == null) {
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text('Please sign in to save favorites'),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                    return;
                  }
                  try {
                    await favoritesService.toggleFavorite(item.id, isFavorite);

                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          isFavorite ? 'Removed from favorites' : 'Added to favorites',
                        ),
                        behavior: SnackBarBehavior.floating,
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  } catch (e) {
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text('Could not update favorites: $e'),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                },
              );
            },
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton(
            onPressed: joinDisabled
                ? null // disables button if not logged in or not open
                : () async {
                    final messenger = ScaffoldMessenger.of(context);

                    try {
                      await actions.joinQueue(item.id);

                      messenger.showSnackBar(
                        SnackBar(
                          content: Text('Joined the ${item.name} queue!'),
                        ),
                      );
                    } on FirebaseFunctionsException catch (e) {
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text('Could not join queue: ${e.message ?? e.code}'),
                        ),
                      );
                    } catch (e) {
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text('Something went wrong joining the queue.'),
                        ),
                      );
                    }
                  },
            child: Text(
              !isLoggedIn
                  ? 'Sign in to Join'
                  : isClosedOrPreparing
                      ? statusLabel(item.status)
                      : 'Join Queue',
            ),
          ),
        ),
      ),
      body: ListView(
        children: [
          Hero(
            tag: 'hero-${item.id}',
            child: AspectRatio(
              aspectRatio: 16 / 10,
              child: Image.network(
                item.imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: Colors.grey.shade300,
                  alignment: Alignment.center,
                  child: const Icon(Icons.image_not_supported),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      item.name,
                      style: Theme.of(context).textTheme.headlineSmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: statusColor(item.status).withOpacity(0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        statusLabel(item.status),
                        style: TextStyle(
                          color: statusColor(item.status),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(Icons.place, size: 18, color: Colors.grey.shade700),
                    const SizedBox(width: 6),
                    Text(
                      item.location,
                      style: TextStyle(color: Colors.grey.shade800),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    _Chip(icon: Icons.schedule, label: item.waitTime),
                    _Chip(icon: Icons.category, label: item.category),
                    _Chip(icon: Icons.star, label: item.rating.toStringAsFixed(1)),
                    _Chip(
                        icon: Icons.circle,
                        label: 'Status: ${statusLabel(item.status)}'),
                    if (item.isPopular)
                      const _Chip(
                        icon: Icons.local_fire_department,
                        label: 'Popular',
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  item.description,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 10),
                Text(
                  'Live Queue Info',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const _Stat(label: 'In Queue', value: '12'),
                    const SizedBox(width: 24),
                    _Stat(label: 'Avg. Wait', value: item.waitTime),
                    const SizedBox(width: 24),
                    const _Stat(label: 'Service Rate', value: '4/min'),
                  ],
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: scheme.onSurfaceVariant),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: Theme.of(context)
              .textTheme
              .titleLarge
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
        Text(label, style: TextStyle(color: Colors.grey.shade600)),
      ],
    );
  }
}