/// UK clock time for a UTC instant.
///
/// British Summer Time runs from 01:00 UTC on the last Sunday in March to
/// 01:00 UTC on the last Sunday in October.
DateTime toUkTime(DateTime instant) {
  final utc = instant.toUtc();
  final start = _lastSundayAtOne(utc.year, DateTime.march);
  final end = _lastSundayAtOne(utc.year, DateTime.october);
  final summer = !utc.isBefore(start) && utc.isBefore(end);
  return summer ? utc.add(const Duration(hours: 1)) : utc;
}

/// The instant at which a UK calendar date begins. [date] is in UK time.
DateTime ukMidnight(DateTime date) {
  final winter = DateTime.utc(date.year, date.month, date.day);
  final summer = winter.subtract(const Duration(hours: 1));
  return toUkTime(summer).day == winter.day ? summer : winter;
}

DateTime _lastSundayAtOne(int year, int month) {
  final lastDay = DateTime.utc(year, month + 1, 0, 1);
  return lastDay.subtract(Duration(days: lastDay.weekday % 7));
}
