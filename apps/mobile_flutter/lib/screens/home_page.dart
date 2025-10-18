import 'package:flutter/material.dart';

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
