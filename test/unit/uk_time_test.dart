import 'package:flutter_test/flutter_test.dart';
import 'package:gb_wind_atlas/core/domain/uk_time.dart';
import 'package:gb_wind_atlas/core/presentation/utils/format_time.dart';

void main() {
  test('winter time matches UTC and summer time is one hour ahead', () {
    expect(formatUkClock(DateTime.utc(2026, 12, 28, 17)), '17:00');
    expect(formatUkClock(DateTime.utc(2026, 7, 1, 17, 30)), '18:30');
  });

  test('clocks change at 01:00 UTC on the last Sunday', () {
    expect(formatUkClock(DateTime.utc(2026, 3, 29, 0, 59)), '00:59');
    expect(formatUkClock(DateTime.utc(2026, 3, 29, 1)), '02:00');
    expect(formatUkClock(DateTime.utc(2026, 10, 25, 0, 59)), '01:59');
    expect(formatUkClock(DateTime.utc(2026, 10, 25, 1)), '01:00');
  });

  test('a change on the last day of the month is found', () {
    // 31 March 2030 and 31 October 2027 are both Sundays.
    expect(formatUkClock(DateTime.utc(2030, 3, 31, 1)), '02:00');
    expect(formatUkClock(DateTime.utc(2027, 10, 31, 1)), '01:00');
  });

  test('a UK date begins at midnight on UK clocks', () {
    expect(
      ukMidnight(DateTime.utc(2026, 12, 28, 17)),
      DateTime.utc(2026, 12, 28),
    );
    expect(ukMidnight(DateTime.utc(2026, 7, 1)), DateTime.utc(2026, 6, 30, 23));
    // The clocks change after midnight, so these days are 23 and 25 hours long.
    expect(ukMidnight(DateTime.utc(2026, 3, 29)), DateTime.utc(2026, 3, 29));
    expect(
      ukMidnight(DateTime.utc(2026, 3, 30)),
      DateTime.utc(2026, 3, 29, 23),
    );
    expect(
      ukMidnight(DateTime.utc(2026, 10, 25)),
      DateTime.utc(2026, 10, 24, 23),
    );
    expect(ukMidnight(DateTime.utc(2026, 10, 26)), DateTime.utc(2026, 10, 26));
  });

  test('writes lengths of time in hours', () {
    expect(formatHours(const Duration(minutes: 30)), '0.5 hours');
    expect(formatHours(const Duration(hours: 1)), '1 hour');
    expect(formatHours(const Duration(minutes: 270), short: true), '4.5 h');
  });
}
