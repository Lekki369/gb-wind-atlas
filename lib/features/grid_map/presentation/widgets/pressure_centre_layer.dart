import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../domain/isobars.dart';

/// Names the middle of each high and low, with its pressure in hPa. A name that
/// would be cut off at the edge of the map is left out.
class PressureCentreLayer extends StatelessWidget {
  const PressureCentreLayer({required this.centres, super.key});

  static const _size = Size(56, 38);

  final List<PressureCentre> centres;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final camera = MapCamera.of(context);
    // Where the middle of a name can be.
    final inside = EdgeInsets.symmetric(
      horizontal: _size.width / 2,
      vertical: _size.height / 2,
    ).deflateRect(Offset.zero & camera.size);
    return MarkerLayer(
      markers: [
        for (final (:high, :pressure, :place) in centres.where(
          (centre) => inside.contains(camera.getOffsetFromOrigin(centre.place)),
        ))
          Marker(
            point: place,
            width: _size.width,
            height: _size.height,
            child: Text.rich(
              TextSpan(
                text: high ? 'High' : 'Low',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
                children: [
                  TextSpan(
                    text: '\n$pressure',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                height: 1.15,
                color: colors.ink,
                // Keeps the name clear of the lines behind it.
                shadows: [
                  for (final offset in const [
                    Offset(1.5, 0),
                    Offset(-1.5, 0),
                    Offset(0, 1.5),
                    Offset(0, -1.5),
                  ])
                    Shadow(color: colors.sea, offset: offset, blurRadius: 2),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
