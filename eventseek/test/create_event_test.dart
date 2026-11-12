import 'package:eventseek/screens/create_event_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 11, 6, 12);

  test('validateSchedule', () {
    expect(validateSchedule(null, null, now), isNotNull);
    expect(validateSchedule(now.subtract(const Duration(hours: 1)),
        now.add(const Duration(hours: 2)), now), contains('futuro'));
    expect(validateSchedule(now.add(const Duration(hours: 3)),
        now.add(const Duration(hours: 2)), now), contains('después'));
    expect(validateSchedule(now.add(const Duration(hours: 1)),
        now.add(const Duration(hours: 4)), now), isNull);
  });
}
