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
  final String status;
  final bool isFavorite;      
  final int? currentQueueSize;
  final bool isOpen;

  const QueueItem({
    required this.id,
    required this.name,
    required this.category,
    required this.waitTime,
    required this.imageUrl,
    required this.rating,
    required this.location,
    required this.isPopular,
    required this.description,
    required this.status,
    this.isFavorite = false,  
    this.currentQueueSize,
    this.isOpen = true,
  });
}