import 'package:flutter/material.dart';
import '../models/queue_item.dart';

class QueueDetailPage extends StatelessWidget {
  const QueueDetailPage({super.key, required this.item});
  final QueueItem item;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(item.name)),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton(
            onPressed: () {
              //  wire up to your backend/queue service
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Requested to join ${item.name} queue')),
              );
            },
            child: const Text('Join Queue'),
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
                Text(item.name, style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(Icons.place, size: 18, color: Colors.grey.shade700),
                    const SizedBox(width: 6),
                    Text(item.location, style: TextStyle(color: Colors.grey.shade800)),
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
                    if (item.isPopular) const _Chip(icon: Icons.local_fire_department, label: 'Popular'),
                  ],
                ),
                const SizedBox(height: 16),
                Text(item.description, style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 10),
                Text('Live Queue Info', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _Stat(label: 'In Queue', value: '12'),
                    const SizedBox(width: 24),
                    _Stat(label: 'Avg. Wait', value: item.waitTime),
                    const SizedBox(width: 24),
                    _Stat(label: 'Service Rate', value: '4/min'),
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Theme.of(context).colorScheme.onSurfaceVariant),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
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
        Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
        Text(label, style: TextStyle(color: Colors.grey.shade600)),
      ],
    );
  }
}
