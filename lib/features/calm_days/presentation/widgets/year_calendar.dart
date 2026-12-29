import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/utils/format_number.dart';
import '../../../../core/presentation/utils/format_time.dart';
import '../../domain/models/calm_record.dart';
import '../../domain/models/wind_day.dart';
import 'calendar_layout.dart';
import 'day_square.dart';

/// Every day of a year, coloured by how much of the electricity the wind made.
/// Tapping a day chooses it, and so do the arrow keys.
class YearCalendar extends HookWidget {
  const YearCalendar({
    required this.year,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final CalmYear year;
  final DateTime selected;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    // The day whose numbers show beside it, from a mouse, a tap or a key.
    final pointed = useState<DateTime?>(null);
    final focus = useFocusNode();
    final focused = useState(false);
    useEffect(() {
      pointed.value = null;
      return null;
    }, [year.year]);

    void choose(DateTime? date) {
      if (date == null || year.on(date) == null) return;
      onSelected(date);
      pointed.value = date;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final layout = CalendarLayout(
          year: year.year,
          width: constraints.maxWidth,
        );
        final day = switch (pointed.value) {
          null => null,
          final date => year.on(date),
        };
        return Semantics(
          label:
              'Calendar of ${year.year}. The list under it has the same calm '
              'days.',
          child: Focus(
            focusNode: focus,
            onFocusChange: (value) => focused.value = value,
            onKeyEvent: (_, event) {
              final target = _target(event, layout);
              if (target == null) return KeyEventResult.ignored;
              choose(target);
              return KeyEventResult.handled;
            },
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              onHover: (event) =>
                  pointed.value = layout.dateAt(event.localPosition),
              onExit: (_) => pointed.value = null,
              child: GestureDetector(
                onTapUp: (tap) {
                  focus.requestFocus();
                  choose(layout.dateAt(tap.localPosition));
                },
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    CustomPaint(
                      size: layout.size,
                      painter: _CalendarPainter(
                        layout: layout,
                        year: year,
                        selected: selected,
                        pointed: day?.date,
                        focused: focused.value,
                        colors: colors,
                      ),
                    ),
                    if (day != null)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomSingleChildLayout(
                            delegate: _BubblePosition(layout.rectOf(day.date)),
                            child: _Bubble(day: day, fleet: year.fleet),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// The day that an arrow key moves to. One direction is a day, and the other is
  /// a month.
  DateTime? _target(KeyEvent event, CalendarLayout layout) {
    if (event is KeyUpEvent) return null;
    final (column, row) = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowLeft => (-1, 0),
      LogicalKeyboardKey.arrowRight => (1, 0),
      LogicalKeyboardKey.arrowUp => (0, -1),
      LogicalKeyboardKey.arrowDown => (0, 1),
      _ => (0, 0),
    };
    if (column == 0 && row == 0) return null;
    final (months, days) = layout.monthsAcross ? (column, row) : (row, column);
    if (months == 0) return selected.add(Duration(days: days));
    // From the 31st, a shorter month opens on its last day.
    final last = DateTime.utc(selected.year, selected.month + months + 1, 0);
    return selected.day > last.day
        ? last
        : DateTime.utc(selected.year, selected.month + months, selected.day);
  }
}

class _CalendarPainter extends CustomPainter {
  const _CalendarPainter({
    required this.layout,
    required this.year,
    required this.selected,
    required this.pointed,
    required this.focused,
    required this.colors,
  });

  final CalendarLayout layout;
  final CalmYear year;
  final DateTime selected;
  final DateTime? pointed;
  final bool focused;
  final AppColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    for (final day in [1, 5, 10, 15, 20, 25, 30]) {
      _write(canvas, '$day', layout.dayLabel(day));
    }
    _write(canvas, 'Calm', layout.totalsLabel);
    for (var month = 1; month <= 12; month++) {
      final name = monthName(month);
      final narrow = layout.monthsAcross && layout.cell.width < 24;
      _write(canvas, narrow ? name[0] : name, layout.monthLabel(month));
      if (year.on(DateTime.utc(year.year, month)) != null) {
        final calm = year.calmDays.where((day) => day.date.month == month);
        _write(canvas, '${calm.length}', layout.monthTotal(month), bold: true);
      }
    }

    for (
      var date = DateTime.utc(year.year);
      date.year == year.year;
      date = date.add(const Duration(days: 1))
    ) {
      final day = year.on(date);
      paintDay(
        canvas,
        layout.rectOf(date).deflate(1),
        level: day?.level(year.fleet),
        dark: year.fleet == Fleet.then && (day?.isDark ?? false),
        colors: colors,
      );
    }
    if (pointed case final date?) _outline(canvas, date, 1.5);
    if (selected.year == year.year) {
      _outline(canvas, selected, focused ? 3.5 : 2.5);
    }
  }

  /// A ring in the text colour, with a gap that sets it off from the day.
  void _outline(Canvas canvas, DateTime date, double width) {
    final area = layout.rectOf(date);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(area, const Radius.circular(4)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width + 2
          ..color = colors.surface,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(area, const Radius.circular(4)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = colors.ink,
      );
  }

  void _write(Canvas canvas, String text, Offset middle, {bool bold = false}) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Roboto',
          fontSize: 11,
          color: bold ? colors.ink : colors.mutedInk,
          fontWeight: bold ? FontWeight.w500 : null,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter
      ..paint(canvas, middle - painter.size.center(Offset.zero))
      ..dispose();
  }

  @override
  bool shouldRepaint(_CalendarPainter old) =>
      old.layout.size != layout.size ||
      old.year != year ||
      old.selected != selected ||
      old.pointed != pointed ||
      old.focused != focused ||
      old.colors != colors;
}

/// Above the day, or below it in the top rows, and never past the sides.
class _BubblePosition extends SingleChildLayoutDelegate {
  const _BubblePosition(this.day);

  final Rect day;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final above = day.top - childSize.height - 6;
    return Offset(
      (day.center.dx - childSize.width / 2).clamp(
        0,
        size.width - childSize.width,
      ),
      above >= 0 ? above : day.bottom + 6,
    );
  }

  @override
  bool shouldRelayout(_BubblePosition old) => old.day != day;
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.day, required this.fleet});

  final WindDay day;
  final Fleet fleet;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final share = day.share(fleet);
    final calm = day.isCalm(fleet);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.ink,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Text.rich(
          TextSpan(
            text: share == null
                ? 'Not known yet'
                : '${formatPercent(share)} from wind',
            style: const TextStyle(fontWeight: FontWeight.w700),
            children: [
              TextSpan(
                text:
                    '\n${formatWeekday(day.date)} ${formatDay(day.date)}'
                    '${!calm
                        ? ''
                        : fleet == Fleet.then && day.isDark
                        ? ', calm and dark'
                        : ', calm'}',
                style: const TextStyle(fontWeight: FontWeight.w400),
              ),
            ],
          ),
          style: TextStyle(color: colors.surface, fontSize: 13, height: 1.35),
        ),
      ),
    );
  }
}
