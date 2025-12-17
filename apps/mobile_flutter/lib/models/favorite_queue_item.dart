// lib/models/favorite_queue_item.dart
enum QueueStatus { open, busy, closedSoon }

class FavoriteQueueItem {
  final String id;
  final String name;
  final String category;
  final String waitTime;
  final String imageUrl;
  final String distance;    
  final DateTime lastJoined;
  final QueueStatus status;  
  final String rawStatus;
  final int peopleInQueue;   
  final bool isOpen;

  const FavoriteQueueItem({
    required this.id,
    required this.name,
    required this.category,
    required this.waitTime,
    required this.imageUrl,
    required this.distance,
    required this.lastJoined,
    required this.status,
    required this.rawStatus,
    required this.peopleInQueue,
    required this.isOpen,
  });
}