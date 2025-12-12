import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_flutter/utils/queue_mapper.dart';

void main() {
  group('formatWaitTime', () {
    test('returns "No wait" when nobody is waiting', () {
      expect(formatWaitTime(0, 5), 'No wait');
      expect(formatWaitTime(-2, 5), 'No wait');
    });

    test('handles avg provided in seconds per person (>20)', () {
      // 3 people * 2 minutes each = 6 minutes => falls in 5–15 bucket
      expect(formatWaitTime(3, 120), '5–15 min');
    });

    test('handles avg provided as customers per minute (<=20)', () {
      // 2 customers per minute, 3 waiting => ~1.5 minutes => round up to 2
      expect(formatWaitTime(3, 2), '1–5 min');
    });

    test('falls back to dash when avg is missing or invalid', () {
      expect(formatWaitTime(4, null), '—');
      expect(formatWaitTime(4, 'bad'), '—');
    });
  });
}
