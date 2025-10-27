import 'package:cloud_firestore/cloud_firestore.dart';

class QueueItem {
  final String id;
  final String name;
  final String category;
  final String waitTime;
  final String imageUrl;
  final double rating;
  final String location;
  final bool isPopular;
  final String description;

  QueueItem({
    required this.id,
    required this.name,
    required this.category,
    required this.waitTime,
    required this.imageUrl,
    required this.rating,
    required this.location,
    required this.isPopular,
    required this.description,
  });

  factory QueueItem.fromFirestore(DocumentSnapshot doc) {
    final m = doc.data() as Map<String, dynamic>? ?? {};
    final waiting = (m['waitingCount'] ?? 0) as int;
    final rate = (m['avgServiceRatePerMin'] ?? 1) as num;
    final minutes = rate > 0 ? (waiting / rate).ceil() : 0;
    final eta = minutes > 0 ? '$minutes min (est)' : '—';

    return QueueItem(
      id: doc.id,
      name: m['name'] ?? '',
      category: m['category'] ?? '',
      waitTime: eta,
      imageUrl: m['imageUrl'] ?? '',
      rating: (m['rating'] ?? 0).toDouble(),
      location: m['location'] ?? '',
      isPopular: (m['isPopular'] ?? false) as bool,
      description: m['description'] ?? '',
    );
  }
}
