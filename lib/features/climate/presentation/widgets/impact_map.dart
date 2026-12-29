import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/utils/format_time.dart';
import '../../../../core/presentation/widgets/source_link.dart';
import '../../domain/models/el_nino_impacts.dart';

/// A world map of numbered impacts, with the same numbers in a list below.
class ImpactMap extends HookWidget {
  const ImpactMap({required this.impacts, required this.land, super.key});

  final List<Impact> impacts;
  final List<List<Offset>> land;

  @override
  Widget build(BuildContext context) {
    final selected = useState<int?>(null);
    void select(int index) =>
        selected.value = selected.value == index ? null : index;

    Widget group(String title, ImpactKind kind) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        const SizedBox(height: 4),
        for (final (index, impact) in impacts.indexed)
          if (impact.kind == kind)
            _ImpactRow(
              number: index + 1,
              impact: impact,
              selected: selected.value == index,
              onTap: () => select(index),
            ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final reported = group('Reported so far', ImpactKind.reported);
        final forecast = group(
          'Forecast for January to March',
          ImpactKind.forecast,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _WorldMap(
              impacts: impacts,
              land: land,
              selected: selected.value,
              onSelect: select,
              width: constraints.maxWidth,
            ),
            const SizedBox(height: 16),
            const _Legend(),
            const SizedBox(height: 24),
            if (constraints.maxWidth >= 720)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 32,
                children: [
                  Expanded(child: reported),
                  Expanded(child: forecast),
                ],
              )
            else ...[
              reported,
              const SizedBox(height: 24),
              forecast,
            ],
          ],
        );
      },
    );
  }
}

class _WorldMap extends StatelessWidget {
  const _WorldMap({
    required this.impacts,
    required this.land,
    required this.selected,
    required this.onSelect,
    required this.width,
  });

  final List<Impact> impacts;
  final List<List<Offset>> land;
  final int? selected;
  final ValueChanged<int> onSelect;
  final double width;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final size = Size(width, width * 0.48);
    final pin = width < 560 ? 20.0 : 28.0;
    // The selected pin is drawn last, on top of its neighbours.
    final order = [
      for (var i = 0; i < impacts.length; i++)
        if (i != selected) i,
      ?selected,
    ];
    return SizedBox.fromSize(
      size: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          CustomPaint(size: size, painter: _LandPainter(land, colors.line)),
          for (final index in order)
            _positioned(
              _project(
                Offset(impacts[index].longitude, impacts[index].latitude),
                size,
              ),
              pin,
              Tooltip(
                message: impacts[index].place,
                child: GestureDetector(
                  onTap: () => onSelect(index),
                  child: _Badge(
                    number: index + 1,
                    impact: impacts[index],
                    size: pin,
                    selected: index == selected,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _positioned(Offset center, double pin, Widget child) => Positioned(
    left: center.dx - pin / 2,
    top: center.dy - pin / 2,
    child: child,
  );
}

const _north = 80.0;
const _south = -56.0;

Offset _project(Offset point, Size size) => Offset(
  (point.dx + 180) / 360 * size.width,
  (_north - point.dy) / (_north - _south) * size.height,
);

class _LandPainter extends CustomPainter {
  const _LandPainter(this.land, this.color);

  final List<List<Offset>> land;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final path = Path();
    for (final ring in land) {
      path.addPolygon([for (final point in ring) _project(point, size)], true);
    }
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_LandPainter old) =>
      old.land != land || old.color != color;
}

Color _effectColor(AppColors colors, ImpactEffect effect) => switch (effect) {
  ImpactEffect.wetter => colors.blue,
  ImpactEffect.drier => colors.orange,
};

/// Filled for something reported, outlined for a forecast.
class _Badge extends StatelessWidget {
  const _Badge({
    required this.number,
    required this.impact,
    required this.size,
    this.selected = false,
  });

  final int number;
  final Impact impact;
  final double size;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final color = _effectColor(colors, impact.effect);
    final filled = impact.kind == ImpactKind.reported;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: filled ? color : colors.surface,
        border: Border.all(color: filled ? colors.surface : color, width: 2),
        boxShadow: [
          if (selected) BoxShadow(color: colors.ink, spreadRadius: 2),
        ],
      ),
      child: Text(
        '$number',
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontSize: size * 0.46,
          height: 1,
          fontWeight: FontWeight.w700,
          color: filled ? Colors.white : colors.ink,
        ),
      ),
    );
  }
}

class _ImpactRow extends StatelessWidget {
  const _ImpactRow({
    required this.number,
    required this.impact,
    required this.selected,
    required this.onTap,
  });

  final int number;
  final Impact impact;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final citation = impact.citation;
    return Semantics(
      selected: selected,
      child: Material(
        color: selected ? colors.page : colors.surface,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                _Badge(number: number, impact: impact, size: 28),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${impact.place}: ${impact.effect.name}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(impact.summary),
                      SourceLink(
                        label:
                            '${citation.source}, '
                            '${formatDay(citation.published)}',
                        uri: citation.uri,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    Widget item(String label, {required Color? fill, required Color border}) =>
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: fill,
                border: Border.all(color: border, width: 2),
              ),
            ),
            Text(label),
          ],
        );
    return Wrap(
      spacing: 20,
      runSpacing: 8,
      children: [
        item('Wetter', fill: colors.blue, border: colors.blue),
        item('Drier', fill: colors.orange, border: colors.orange),
        item('Reported', fill: colors.mutedInk, border: colors.mutedInk),
        item('Forecast', fill: null, border: colors.mutedInk),
      ],
    );
  }
}
