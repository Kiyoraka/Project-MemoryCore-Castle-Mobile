import 'package:castlemobile/dates.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the greeting follows the hour', () {
    String at(int hour) => greetingFor(DateTime(2026, 12, 30, hour));
    expect(
      [at(4), at(5), at(11), at(12), at(17), at(18), at(23)],
      [
        'Good evening',
        'Good morning',
        'Good morning',
        'Good afternoon',
        'Good afternoon',
        'Good evening',
        'Good evening',
      ],
    );
  });

  test('a week starts on Monday and crosses the year', () {
    final week = weekOf(DateTime(2026, 12, 30, 23, 59));
    expect(week.first, DateTime(2026, 12, 28));
    expect(week.last, DateTime(2027, 1, 3));
    expect(weekdayName(DateTime(2026, 12, 30)), 'Wednesday');
    expect(weekOf(DateTime(2027, 1, 3)).first, DateTime(2026, 12, 28));
  });
}
