import 'package:material_ui/material_ui.dart';

/// A mark from a chart beside its name.
class ChartKey extends StatelessWidget {
  const ChartKey.line({
    required this.label,
    required this.color,
    this.dashes,
    this.strong = false,
    super.key,
  }) : _size = const Size(28, 3);

  const ChartKey.area({required this.label, required this.color, super.key})
    : dashes = null,
      strong = false,
      _size = const Size(20, 14);

  final String label;
  final Color color;

  /// The lengths of a dash and the space after it.
  final List<int>? dashes;
  final bool strong;
  final Size _size;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 8,
    children: [
      CustomPaint(size: _size, painter: _MarkPainter(color, dashes)),
      Flexible(
        child: Text(
          label,
          style: strong ? const TextStyle(fontWeight: FontWeight.w700) : null,
        ),
      ),
    ],
  );
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.color, this.dashes);

  final Color color;
  final List<int>? dashes;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.height;
    final [on, off] = dashes ?? [size.width.round(), 0];
    for (var x = 0.0; x < size.width; x += on + off) {
      final end = (x + on).clamp(0.0, size.width);
      canvas.drawLine(
        Offset(x, size.height / 2),
        Offset(end, size.height / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.color != color || old.dashes != dashes;
}
