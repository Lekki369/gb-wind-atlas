import 'dart:ui' show lerpDouble;

import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/presentation/theme/app_theme.dart';
import '../../../../core/presentation/widgets/open_meteo_link.dart';
import '../../../../core/presentation/widgets/source_link.dart';
import '../../domain/models/wind_farm.dart';
import '../providers/grid_map_providers.dart';
import 'cable_layer.dart';
import 'place_layer.dart';
import 'pressure_layer.dart';
import 'turbine_layer.dart';
import 'wind_farm_layer.dart';
import 'wind_layer.dart';

/// Great Britain with its weather, its large wind farms and the cables to other
/// countries.
class WindMap extends HookConsumerWidget {
  const WindMap({
    required this.selected,
    required this.onSelected,
    required this.covered,
    super.key,
  });

  final WindFarm? selected;
  final ValueChanged<WindFarm> onSelected;

  /// The edges hidden behind panels, which the camera keeps clear of.
  final EdgeInsets covered;

  static final _wholeCountry = LatLngBounds(
    const LatLng(49.9, -7.8),
    const LatLng(60.8, 5.4),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final map = useMemoized(MapController.new);
    useEffect(() => map.dispose, [map]);

    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final motionOn = useState(true);
    final moving = motionOn.value && !reducedMotion;
    final motion = useAnimationController(duration: const Duration(seconds: 2));
    useEffect(() {
      moving ? motion.repeat() : motion.stop();
      return null;
    }, [moving]);

    final weatherOn = useState(true);

    final flight = useAnimationController(
      duration: const Duration(milliseconds: 900),
    );
    final route = useRef<(MapCamera, MapCamera)?>(null);
    useEffect(() {
      void step() {
        if (route.value case (final from, final to)?) {
          final t = Curves.easeInOutCubic.transform(flight.value);
          map.move(
            LatLng(
              lerpDouble(from.center.latitude, to.center.latitude, t)!,
              lerpDouble(from.center.longitude, to.center.longitude, t)!,
            ),
            lerpDouble(from.zoom, to.zoom, t)!,
          );
        }
      }

      flight.addListener(step);
      return () => flight.removeListener(step);
    }, [flight]);

    // Whether the reader has moved the map since it last fitted something.
    final moved = useRef(false);
    void show(CameraFit fit) {
      moved.value = false;
      route.value = (map.camera, fit.fit(map.camera));
      reducedMotion ? flight.value = 1 : flight.forward(from: 0);
    }

    final wholeCountry = CameraFit.bounds(
      bounds: _wholeCountry,
      // Room for the cable labels at the sides, and below for France's label
      // above the map credit.
      padding: covered + const EdgeInsets.fromLTRB(40, 12, 40, 42),
    );
    final fit = switch (selected) {
      null => wholeCountry,
      final farm => CameraFit.bounds(bounds: _around(farm), padding: covered),
    };
    final previous = usePrevious(selected);
    useEffect(() {
      if (selected?.id == previous?.id) return null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) show(fit);
      });
      return null;
    }, [selected?.id]);

    final size = MediaQuery.sizeOf(context);
    final previousSize = usePrevious(size);
    useEffect(() {
      if (previousSize == null) return null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted || moved.value) return;
        flight.stop();
        map.fitCamera(fit);
      });
      return null;
    }, [size]);

    final land = ref.watch(landProvider).value;
    return Semantics(
      container: true,
      label:
          'Map of wind, wind farms and power cables. The panel lists the same '
          'figures.',
      child: Stack(
        children: [
          ExcludeSemantics(
            child: FlutterMap(
              mapController: map,
              options: MapOptions(
                initialCenter: _wholeCountry.center,
                initialCameraFit: wholeCountry,
                minZoom: 4,
                maxZoom: 13,
                backgroundColor: colors.sea,
                backgroundGridOptions: null,
                // Wide enough for the first view beside the panel.
                cameraConstraint: CameraConstraint.containCenter(
                  bounds: LatLngBounds(
                    const LatLng(44, -24),
                    const LatLng(66, 18),
                  ),
                ),
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
                onPositionChanged: (_, byHand) {
                  if (!byHand) return;
                  flight.stop();
                  moved.value = true;
                },
              ),
              children: [
                // Its own boundary, so that moving marks do not redraw it.
                RepaintBoundary(
                  child: Stack(
                    children: [
                      if (land != null)
                        PolygonLayer(
                          polygons: [
                            for (final outline in land.elsewhere)
                              Polygon(
                                points: outline,
                                color: colors.land,
                                borderColor: colors.sea,
                                borderStrokeWidth: 1,
                              ),
                            for (final outline in land.greatBritain) ...[
                              Polygon(
                                points: outline,
                                borderColor: colors.coast.withValues(
                                  alpha: 0.18,
                                ),
                                borderStrokeWidth: 7,
                              ),
                              Polygon(
                                points: outline,
                                color: colors.greatBritain,
                                borderColor: colors.coast,
                                borderStrokeWidth: 1,
                              ),
                            ],
                          ],
                        ),
                      if (weatherOn.value) const PressureLayer(),
                    ],
                  ),
                ),
                if (weatherOn.value) WindLayer(motion: moving ? motion : null),
                const RepaintBoundary(child: PlaceLayer()),
                CableLayer(motion: motion),
                TurbineLayer(motion: motion),
                WindFarmLayer(
                  motion: motion,
                  selected: selected,
                  onSelected: onSelected,
                ),
              ],
            ),
          ),
          Positioned(
            top: 16,
            right: 16,
            child: _MapControls(
              moving: moving,
              weatherOn: weatherOn.value,
              onZoom: (change) {
                flight.stop();
                moved.value = true;
                map.move(
                  map.camera.center,
                  (map.camera.zoom + change).clamp(4, 13),
                );
              },
              onWholeCountry: () => show(wholeCountry),
              onWeather: () => weatherOn.value = !weatherOn.value,
              onMotion: reducedMotion
                  ? null
                  : () => motionOn.value = !motionOn.value,
            ),
          ),
          Positioned(
            left: covered.left == 0 ? 8 : null,
            right: 8,
            bottom: covered.bottom + 2,
            child: Wrap(
              alignment: covered.left == 0
                  ? WrapAlignment.start
                  : WrapAlignment.end,
              spacing: 12,
              children: [
                if (weatherOn.value) const OpenMeteoLink(small: true),
                SourceLink(
                  label: '© OpenStreetMap contributors',
                  uri: Uri.https('www.openstreetmap.org', '/copyright'),
                  small: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static LatLngBounds _around(WindFarm farm) {
    final reach = farm.offshore ? 0.13 : 0.07;
    final LatLng(:latitude, :longitude) = farm.position;
    return LatLngBounds(
      LatLng(latitude - reach, longitude - reach * 1.8),
      LatLng(latitude + reach, longitude + reach * 1.8),
    );
  }
}

class _MapControls extends StatelessWidget {
  const _MapControls({
    required this.moving,
    required this.weatherOn,
    required this.onZoom,
    required this.onWholeCountry,
    required this.onWeather,
    required this.onMotion,
  });

  final bool moving;
  final bool weatherOn;
  final ValueChanged<double> onZoom;
  final VoidCallback onWholeCountry;
  final VoidCallback onWeather;
  final VoidCallback? onMotion;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.line),
        borderRadius: BorderRadius.circular(10),
      ),
      child: IconButtonTheme(
        data: IconButtonThemeData(
          style: IconButton.styleFrom(
            // Keeps the buttons clear of the cable labels on a phone, and on the
            // map when it is held sideways.
            tapTargetSize: MediaQuery.sizeOf(context).shortestSide < 500
                ? MaterialTapTargetSize.shrinkWrap
                : null,
          ),
        ),
        child: Column(
          children: [
            IconButton(
              tooltip: 'Zoom in',
              onPressed: () => onZoom(1),
              icon: const Icon(Icons.add),
            ),
            IconButton(
              tooltip: 'Zoom out',
              onPressed: () => onZoom(-1),
              icon: const Icon(Icons.remove),
            ),
            IconButton(
              tooltip: 'Show all of Great Britain',
              onPressed: onWholeCountry,
              icon: const Icon(Icons.zoom_out_map),
            ),
            IconButton(
              tooltip: weatherOn ? 'Hide the weather' : 'Show the weather',
              isSelected: weatherOn,
              onPressed: onWeather,
              icon: const Icon(Icons.air),
            ),
            IconButton(
              tooltip: moving ? 'Stop motion' : 'Start motion',
              onPressed: onMotion,
              icon: Icon(
                moving ? Icons.motion_photos_paused : Icons.motion_photos_on,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
