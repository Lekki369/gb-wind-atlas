import 'dart:ui';

/// Where each day of a year goes. Months are rows when there is room, and columns
/// on a phone, so that a year never scrolls sideways.
class CalendarLayout {
  CalendarLayout({required this.year, required double width})
    : monthsAcross = width < 620 {
    if (monthsAcross) {
      _origin = const Offset(26, 20);
      cell = Size((width - _origin.dx) / 12, 22);
      size = Size(width, _origin.dy + 31 * cell.height + 22);
    } else {
      _origin = const Offset(36, 20);
      cell = Size((width - _origin.dx - 44) / 31, 26);
      size = Size(width, _origin.dy + 12 * cell.height);
    }
  }

  final int year;
  final bool monthsAcross;
  late final Offset _origin;
  late final Size cell;
  late final Size size;

  Rect rectOf(DateTime date) {
    final (month, day) = (date.month - 1, date.day - 1);
    final (column, row) = monthsAcross ? (month, day) : (day, month);
    return _origin.translate(column * cell.width, row * cell.height) & cell;
  }

  /// Null outside the days of the year.
  DateTime? dateAt(Offset place) {
    final column = ((place.dx - _origin.dx) / cell.width).floor();
    final row = ((place.dy - _origin.dy) / cell.height).floor();
    final (month, day) = monthsAcross ? (column, row) : (row, column);
    if (month < 0 || month > 11 || day < 0) return null;
    final date = DateTime.utc(year, month + 1, day + 1);
    // The 30th of February would be in March.
    return date.month == month + 1 ? date : null;
  }

  /// The middle of the label before a month's days.
  Offset monthLabel(int month) => monthsAcross
      ? Offset(_middleOf(month).dx, _origin.dy / 2)
      : Offset(_origin.dx / 2, _middleOf(month).dy);

  /// The middle of the total after a month's days.
  Offset monthTotal(int month) => monthsAcross
      ? Offset(_middleOf(month).dx, size.height - 11)
      : Offset(size.width - 20, _middleOf(month).dy);

  /// The middle of the label that names the totals.
  Offset get totalsLabel => monthsAcross
      ? Offset(_origin.dx / 2, size.height - 11)
      : Offset(size.width - 20, _origin.dy / 2);

  /// The middle of the label for a day of the month.
  Offset dayLabel(int day) {
    final middle = rectOf(DateTime.utc(year, 1, day)).center;
    return monthsAcross
        ? Offset(_origin.dx / 2, middle.dy)
        : Offset(middle.dx, _origin.dy / 2);
  }

  Offset _middleOf(int month) => rectOf(DateTime.utc(year, month)).center;
}
