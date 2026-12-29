import '../../domain/uk_time.dart';

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// For example "17:30".
String formatUkClock(DateTime instant) {
  final time = toUkTime(instant);
  return '${_two(time.hour)}:${_two(time.minute)}';
}

/// For example "Dec" for 12.
String monthName(int month) => _months[month - 1];

/// For example "28 Dec". [date] is a calendar date, or a time already in UK time.
String formatDay(DateTime date) => '${date.day} ${_months[date.month - 1]}';

/// For example "Mon". [date] is as for [formatDay].
String formatWeekday(DateTime date) => _weekdays[date.weekday - 1];

/// For example "28 Dec 2026".
String formatDate(DateTime date) => '${formatDay(date)} ${date.year}';

/// For example "Nov 2026".
String formatMonth(DateTime date) => '${_months[date.month - 1]} ${date.year}';

/// For example "1 hour" or "4.5 hours", or "4.5 h" when [short].
String formatHours(Duration duration, {bool short = false}) {
  final hours = duration.inMinutes / 60;
  final text = hours.toStringAsFixed(hours == hours.roundToDouble() ? 0 : 1);
  if (short) return '$text h';
  return '$text ${hours == 1 ? 'hour' : 'hours'}';
}

String _two(int value) => value.toString().padLeft(2, '0');
