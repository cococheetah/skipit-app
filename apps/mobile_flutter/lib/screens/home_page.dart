import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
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

  // turn "elle.kim@uiuc.edu" -> "elle.kim"
  String _nameFromEmail(String? email) {
    if (email == null || !email.contains('@')) return 'Guest';
    return email.split('@').first;
  }

  @override
  Widget build(BuildContext context) {
    final fbUser = FirebaseAuth.instance.currentUser; // get firebase user

    // priority:
    // 1. edited name (displayName) from profile page
    // 2. name passed in
    // 3. email before @
    // 4. "Guest" <- this is bad
    final effectiveName =
        (fbUser?.displayName != null && fbUser!.displayName!.isNotEmpty)
            ? fbUser.displayName!
            : (userName.isNotEmpty
                ? userName
                : _nameFromEmail(fbUser?.email));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Home'),
        centerTitle: true,
      ),

      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAddQueueSheet(context),
        icon: const Icon(Icons.add),
        label: const Text('Add Queue'),
      ),

      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Hey, $effectiveName 👋',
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
                          // open queue details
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

  void _openAddQueueSheet(BuildContext context) {
    final partyCtrl = TextEditingController();
    QueueItem? selected;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 16,
          ),
          child: StatefulBuilder(
            builder: (context, setLocal) {
              Future<void> pickPlace() async {
                final result = await showModalBottomSheet<QueueItem>(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.white,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                  ),
                  builder: (_) => _PlacePickerSheet(items: mockQueueItems),
                );
                if (result != null) setLocal(() => selected = result);
              }

              return SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.grey[300],
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const Text(
                      'Add Queue',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),

                    // choose place
                    InkWell(
                      onTap: pickPlace,
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'Place',
                          prefixIcon: const Icon(Icons.place_outlined),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          filled: true,
                          fillColor: Colors.grey[100],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      selected?.name ?? 'Choose a place',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: selected == null
                                            ? Colors.grey[600]
                                            : Colors.black87,
                                      ),
                                    ),
                                    if (selected != null) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        '${selected!.category} • ${selected!.location} • ★ ${selected!.rating.toStringAsFixed(1)}',
                                        style: TextStyle(
                                          color: Colors.grey[700],
                                          fontSize: 12,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Wait: ${selected!.waitTime}',
                                        style: TextStyle(
                                          color: Colors.grey[700],
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const Icon(Icons.keyboard_arrow_down_rounded),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Number of people (optional)
                    TextField(
                      controller: partyCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Number of guest(s)',
                        prefixIcon: Icon(Icons.groups_rounded),
                        border: OutlineInputBorder(),
                        filled: true,
                      ),
                    ),
                    const SizedBox(height: 16),

                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Add Queue'),
                        onPressed: () {
                          if (selected == null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Please choose a place.'),
                              ),
                            );
                            return;
                          }

                          final size = int.tryParse(partyCtrl.text.trim());
                          Navigator.of(sheetContext).pop();

                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Queued at ${selected!.name} • '
                                '${size != null ? '$size people • ' : ''}'
                                'Wait: ${selected!.waitTime}',
                              ),
                            ),
                          );

                          // create queue with selected.id, size in backend
                        },
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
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
        left: 16,
        right: 16,
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            TextField(
              decoration: InputDecoration(
                hintText: 'Search places',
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
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    ...favorites.map(_tile),
                    const Divider(),
                  ],
                  const Padding(
                    padding: EdgeInsets.fromLTRB(8, 8, 8, 6),
                    child: Text(
                      'Explore',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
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
      trailing: q.isPopular
          ? const Icon(Icons.star_rounded, color: Colors.amber)
          : null,
      onTap: () => Navigator.of(context).pop(q),
    );
  }
}