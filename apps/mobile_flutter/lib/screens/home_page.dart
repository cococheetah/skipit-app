import 'package:flutter/material.dart';
import '../models/queue_item.dart';
import '../data/mock_data.dart';

class HomePage extends StatelessWidget {
  final String userName;
  final List<String> queues;

  const HomePage({
    super.key,
    required this.userName,
    required this.queues,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Home'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Hey, $userName 👋',
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Your current queues:',
              style: TextStyle(fontSize: 18),
            ),
            const SizedBox(height: 16),

            if (queues.isEmpty)
              const Text(
                'You’re not in any queues yet.',
                style: TextStyle(color: Colors.grey),
              )
            else
              Expanded(
                child: ListView.builder(
                  itemCount: queues.length,
                  itemBuilder: (context, index) {
                    final queue = queues[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 8),
                      child: ListTile(
                        title: Text(queue),
                        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                        onTap: () {
                        },
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// pick a place from mock_data.dart
class _PlacePickerSheet extends StatefulWidget {
  final List<QueueItem> items;
  const _PlacePickerSheet({required this.items});

  @override
  State<_PlacePickerSheet> createState() => _PlacePickerSheetState();
}

class _PlacePickerSheetState extends State<_PlacePickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.items
        .where((q) => q.name.toLowerCase().contains(_query.toLowerCase().trim()))
        .toList();

    // Favorites first using isPopular, then others
    final favorites = filtered.where((q) => q.isPopular).toList();
    final others = filtered.where((q) => !q.isPopular).toList();

    return Padding(
      padding: EdgeInsets.only(
        left: 16, right: 16, top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40, height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.grey[300], borderRadius: BorderRadius.circular(2),
              ),
            ),
            TextField(
              decoration: InputDecoration(
                hintText: 'Search places/queues',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: Colors.grey[100],
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 8),

            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  if (favorites.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.fromLTRB(8, 12, 8, 6),
                      child: Text(
                        'Favorites',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                    ),
                    ...favorites.map(_tile),
                    const Divider(),
                  ],
                  const Padding(
                    padding: EdgeInsets.fromLTRB(8, 8, 8, 6),
                    child: Text(
                      'Explore',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                  ),
                  ...others.map(_tile),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(QueueItem q) {
    return ListTile(
      leading: CircleAvatar(
        backgroundImage: NetworkImage(q.imageUrl),
      ),
      title: Text(q.name),
      subtitle: Text('${q.category} • ${q.location} • Wait: ${q.waitTime}'),
      trailing: q.isPopular ? const Icon(Icons.star_rounded, color: Colors.amber) : null,
      onTap: () => Navigator.of(context).pop(q),
    );
  }
}