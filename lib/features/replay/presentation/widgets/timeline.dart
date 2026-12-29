import 'dart:math' as math;

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/utils/format_number.dart';
import '../../../../core/domain/uk_time.dart';
import '../../../../core/presentation/utils/format_time.dart';
import '../../../overview/domain/models/generation_history.dart';
import '../../../overview/domain/models/generation_snapshot.dart';
import '../../../overview/presentation/providers/overview_notifier.dart';
import '../providers/replay_notifier.dart';

/// A week of wind output that also chooses the half hour on screen.
class Timeline extends ConsumerWidget {
  const Timeline({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(overviewProvider).value;
    final selected = ref.watch(selectedSnapshotProvider);
    final colors = AppColors.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 720;
    // The same height with and without data, so that the map does not resize.
    final height = wide ? 78.0 : 126.0;
    if (history == null || selected == null) {
      return ColoredBox(
        color: colors.surface,
        child: SizedBox(height: height, width: double.infinity),
      );
    }
    final slider = _WeekSlider(history: history, selected: selected);
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.line)),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(wide ? 16 : 8, 6, wide ? 24 : 16, 6),
        child: wide
            ? Row(
                spacing: 16,
                children: [
                  _ReplayButtons(
                    history: history,
                    selected: selected,
                    wide: wide,
                  ),
                  Expanded(child: slider),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ReplayButtons(
                    history: history,
                    selected: selected,
                    wide: wide,
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: slider,
                  ),
                ],
              ),
      ),
    );
  }
}

class _ReplayButtons extends ConsumerWidget {
  const _ReplayButtons({
    required this.history,
    required this.selected,
    required this.wide,
  });

  final GenerationHistory history;
  final GenerationSnapshot selected;
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final replay = ref.watch(replayProvider);
    final notifier = ref.read(replayProvider.notifier);
    final index = history.snapshots.indexOf(selected);
    // One line at any text size, because the bar has a fixed height.
    final time = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        '${formatDay(toUkTime(selected.start))}, '
        '${formatUkClock(selected.start)}',
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Previous half hour',
          onPressed: index > 0
              ? () => notifier.select(history.snapshots[index - 1].start)
              : null,
          icon: const Icon(Icons.chevron_left),
        ),
        IconButton.filled(
          tooltip: replay.playing ? 'Pause' : 'Play the last seven days',
          onPressed: replay.playing ? notifier.pause : notifier.play,
          icon: Icon(replay.playing ? Icons.pause : Icons.play_arrow),
        ),
        IconButton(
          tooltip: 'Next half hour',
          onPressed: index < history.snapshots.length - 1
              ? () => notifier.select(history.snapshots[index + 1].start)
              : null,
          icon: const Icon(Icons.chevron_right),
        ),
        if (wide) SizedBox(width: 104, child: time) else Expanded(child: time),
        TextButton(
          onPressed: replay.time == null ? null : notifier.showLatest,
          child: const Text('Latest'),
        ),
      ],
    );
  }
}

class _WeekSlider extends ConsumerWidget {
  const _WeekSlider({required this.history, required this.selected});

  final GenerationHistory history;
  final GenerationSnapshot selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final first = history.snapshots.first.start;
    double halfHours(DateTime time) => time.difference(first).inMinutes / 30;
    final length = math.max(1.0, halfHours(history.latest.start));
    GenerationSnapshot at(double value) =>
        history.at(first.add(Duration(minutes: value.round() * 30)));

    return SizedBox(
      height: 64,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: _WeekPainter(
              history: history,
              selected: selected,
              length: length,
              halfHours: halfHours,
              colors: colors,
            ),
          ),
          SliderTheme(
            data: SliderThemeData(
              trackHeight: 0,
              padding: EdgeInsets.zero,
              thumbShape: const RoundSliderThumbShape(
                enabledThumbRadius: 0,
                elevation: 0,
                pressedElevation: 0,
              ),
              overlayColor: colors.blue.withValues(alpha: 0.18),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
              tickMarkShape: SliderTickMarkShape.noTickMark,
              showValueIndicator: ShowValueIndicator.never,
            ),
            child: Slider(
              max: length,
              divisions: length.round(),
              value: halfHours(selected.start).clamp(0, length),
              onChanged: (value) =>
                  ref.read(replayProvider.notifier).select(at(value).start),
              semanticFormatterCallback: (value) {
                final snapshot = at(value);
                final wind = snapshot.wind;
                return '${formatDay(toUkTime(snapshot.start))}, '
                    '${formatUkClock(snapshot.start)}, wind '
                    '${wind == null ? 'not reported' : '${formatGigawatts(wind)} gigawatts'}';
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _WeekPainter extends CustomPainter {
  const _WeekPainter({
    required this.history,
    required this.selected,
    required this.length,
    required this.halfHours,
    required this.colors,
  });

  static const _labelHeight = 16.0;

  final GenerationHistory history;
  final GenerationSnapshot selected;
  final double length;
  final double Function(DateTime time) halfHours;
  final AppColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final bottom = size.height - _labelHeight;
    final highest = history.snapshots.map((s) => s.wind ?? 0).reduce(math.max);
    final top = math.max(5000, (highest / 5000).ceil() * 5000);
    double x(DateTime time) => halfHours(time) / length * size.width;
    double y(int wind) => bottom - wind / top * (bottom - 4);

    final grid = Paint()..color = colors.line;
    canvas.drawLine(Offset(0, bottom), Offset(size.width, bottom), grid);
    var clear = 0.0;
    for (final snapshot in history.snapshots) {
      final day = toUkTime(snapshot.start);
      if (day.hour != 0 || day.minute != 0) continue;
      final left = x(snapshot.start);
      canvas.drawLine(Offset(left, 0), Offset(left, bottom), grid);
      clear = _label(
        canvas,
        formatDay(day),
        Offset(left + 3, bottom + 2),
        size,
        after: clear,
      );
    }
    _label(canvas, '${top ~/ 1000} GW', const Offset(3, 0), size);

    // A missing half hour starts a new run, which breaks the line.
    final runs = <List<Offset>>[];
    DateTime? before;
    for (final snapshot in history.snapshots) {
      final wind = snapshot.wind;
      if (wind == null) continue;
      if (before == null ||
          snapshot.start.difference(before) > const Duration(minutes: 30)) {
        runs.add([]);
      }
      runs.last.add(Offset(x(snapshot.start), y(wind)));
      before = snapshot.start;
    }
    final line = Path();
    final area = Path();
    for (final run in runs) {
      line.addPolygon(run, false);
      area.addPolygon([
        Offset(run.first.dx, bottom),
        ...run,
        Offset(run.last.dx, bottom),
      ], true);
    }
    final playhead = x(selected.start);
    void draw(Rect clip, double strength) {
      canvas
        ..save()
        ..clipRect(clip)
        ..drawPath(
          area,
          Paint()..color = colors.blue.withValues(alpha: 0.18 * strength),
        )
        ..drawPath(
          line,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = colors.blue.withValues(alpha: strength),
        )
        ..restore();
    }

    draw(Rect.fromLTRB(0, 0, playhead, bottom), 1);
    draw(Rect.fromLTRB(playhead, 0, size.width, bottom), 0.35);

    canvas.drawLine(
      Offset(playhead, 0),
      Offset(playhead, bottom),
      Paint()
        ..color = colors.ink
        ..strokeWidth = 1.5,
    );
    if (selected.wind case final wind?) {
      canvas
        ..drawCircle(
          Offset(playhead, y(wind)),
          6,
          Paint()..color = colors.surface,
        )
        ..drawCircle(
          Offset(playhead, y(wind)),
          4,
          Paint()..color = colors.blue,
        );
    }
  }

  /// Leaves out a label that would touch the one before it, which ends at
  /// [after]. Returns where the next one can start.
  double _label(
    Canvas canvas,
    String text,
    Offset at,
    Size size, {
    double after = 0,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: 11, color: colors.mutedInk),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final left = math.min(at.dx, size.width - painter.width);
    final fits = left >= after;
    if (fits) painter.paint(canvas, Offset(left, at.dy));
    final next = fits ? left + painter.width + 4 : after;
    painter.dispose();
    return next;
  }

  @override
  bool shouldRepaint(_WeekPainter old) =>
      old.history != history ||
      old.selected != selected ||
      old.colors != colors;
}
