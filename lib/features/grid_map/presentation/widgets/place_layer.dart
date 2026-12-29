import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';

/// City and sea names, for finding your way around the map.
class PlaceLayer extends StatelessWidget {
  const PlaceLayer({super.key});

  static const _cities = {
    'London': LatLng(51.507, -0.128),
    'Birmingham': LatLng(52.480, -1.903),
    'Manchester': LatLng(53.479, -2.245),
    'Cardiff': LatLng(51.482, -3.179),
    'Plymouth': LatLng(50.371, -4.143),
    'Newcastle': LatLng(54.978, -1.618),
    'Glasgow': LatLng(55.861, -4.250),
    'Edinburgh': LatLng(55.953, -3.189),
    'Aberdeen': LatLng(57.150, -2.094),
    'Inverness': LatLng(57.478, -4.225),
  };

  /// Named on the left, because wind farms cover the other side.
  static const _leftward = {'London', 'Glasgow'};

  /// Left out on small screens, where wind farms cover them.
  static const _crowded = {'Glasgow', 'Edinburgh', 'Manchester', 'Cardiff'};
  static const _seas = {
    'NORTH SEA': LatLng(56.55, 1.9),
    'IRISH SEA': LatLng(53.85, -4.85),
  };

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final style = TextStyle(fontSize: 11, height: 1.2, color: colors.mutedInk);
    final roomy = MapCamera.of(context).zoom >= 5.3;
    return MarkerLayer(
      markers: [
        for (final MapEntry(key: name, value: point) in _cities.entries)
          if (roomy || !_crowded.contains(name))
            Marker(
              point: point,
              width: 90,
              height: 14,
              // Puts the dot, not the middle of the label, on the city.
              alignment: Alignment(_leftward.contains(name) ? -0.94 : 0.94, 0),
              child: Row(
                spacing: 4,
                textDirection: _leftward.contains(name)
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                children: [
                  Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.mutedInk,
                      shape: BoxShape.circle,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      textAlign: _leftward.contains(name)
                          ? TextAlign.right
                          : TextAlign.left,
                      overflow: TextOverflow.ellipsis,
                      textScaler: TextScaler.noScaling,
                      style: style,
                    ),
                  ),
                ],
              ),
            ),
        if (roomy)
          for (final MapEntry(key: name, value: point) in _seas.entries)
            Marker(
              point: point,
              width: 100,
              height: 14,
              child: Text(
                name,
                maxLines: 1,
                textAlign: TextAlign.center,
                textScaler: TextScaler.noScaling,
                style: style.copyWith(fontSize: 10, letterSpacing: 2),
              ),
            ),
      ],
    );
  }
}
