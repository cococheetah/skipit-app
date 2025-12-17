import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/queue_item.dart';

String formatWaitTime(int waitingCount, Object? avg) {
  if (waitingCount <= 0) return 'No wait';
  if (avg is num && avg > 0) {
    double minutesPerPerson;
    if (avg > 20) {
      minutesPerPerson = avg / 60.0; // avg provided in seconds per person
    } else {
      minutesPerPerson = 1.0 / avg; // customers served per minute
    }
    final est = (waitingCount * minutesPerPerson).ceil();
    if (est <= 1) return '~1 min';
    if (est <= 5) return '1–5 min';
    if (est <= 15) return '5–15 min';
    if (est <= 30) return '15–30 min';
    return '$est+ min';
  }
  return '—';
}

QueueItem queueItemFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
  final data = doc.data() ?? <String, dynamic>{};

  final rawWaiting = data['waitingCount'];
  final waitingCount = rawWaiting is num ? rawWaiting.toInt() : 0;
  final avgRaw = data['avgServiceRatePerMin'] ?? data['averageServiceSeconds'];

  final waitLabelFromField = data['waitTime'];
  final computedWait = formatWaitTime(waitingCount, avgRaw);
  final waitTime = (waitLabelFromField is String && waitLabelFromField.isNotEmpty)
      ? waitLabelFromField
      : computedWait;

  final ratingRaw = data['rating'];
  final rating = ratingRaw is num ? ratingRaw.toDouble() : 4.5;
  final rawStatus =
      (data['status'] ?? 'open').toString().trim().toLowerCase();

  return QueueItem(
    id: doc.id,
    name: (data['name'] ?? 'Unnamed').toString(),
    category: (data['category'] ?? 'Queue').toString(),
    waitTime: waitTime,
    imageUrl: (data['imageUrl'] ??
            'https://images.unsplash.com/photo-1529070538774-1843cb3265df?auto=format&fit=crop&w=800')
        .toString(),
    rating: rating,
    location: (data['location'] ?? '').toString(),
    isPopular: (data['isPopular'] ?? false) == true,
    description: (data['description'] ?? '').toString(),
    status: rawStatus,
    isFavorite: false,
    currentQueueSize: waitingCount,
    isOpen: (rawStatus == 'open') && ((data['isOpen'] ?? true) == true),
  );
}