import 'dart:ui';

/// Draws many short lines in one go. [ends] holds both ends of each line.
///
/// On the web, drawing each line by itself or giving it rounded ends nearly
/// halves the map's frame rate. Square ends look the same on lines this thin.
void drawLines(Canvas canvas, List<Offset> ends, Paint paint) {
  if (ends.isEmpty) return;
  canvas.drawPoints(PointMode.lines, ends, paint..strokeCap = StrokeCap.square);
}
